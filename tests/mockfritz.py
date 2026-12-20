#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Minimal FRITZ!Box simulator for testing FBToolsUDF.
Web interface on :8080, TR-064 on :49000, call monitor on :1012.
Implements: login_sid.lua (PBKDF2 + MD5), TR-064 SOAP with content level auth,
AHA homeautoswitch.lua, data.lua (boxname, kids_blacklist), /api/v0 (smarthome, vpn),
/cgi-bin/firmwarecfg (config export), jason_boxinfo.xml, system_status."""
import hashlib, os, re, socket, sys, threading, time, json, html
from http.server import ThreadingHTTPServer, BaseHTTPRequestHandler
from urllib.parse import urlparse, parse_qs

USER, PASSWORD = "fritz1234", "geheimä€!"   # contains umlaut and euro sign
REALM = "F!Box SOAP-Auth"
STATE = {"sids": set(), "nonce": None, "pbkdf2_challenge": None, "md5_challenge": None,
         "wlan": {1: 1, 2: 1, 3: 0}, "tam": {0: 1, 1: 0}, "boxname": "TestBox",
         "blacklist": ["a.example", "b.example"], "routes": [], "barring": [], "dialed": [],
         "switch": 0, "log": []}
LOG = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "mock.log"), "a")

def log(msg):
    LOG.write(time.strftime("%H:%M:%S ") + msg + "\n"); LOG.flush()

def pbkdf2_resp(ch, pw):
    p = ch.split("$")
    h1 = hashlib.pbkdf2_hmac("sha256", pw.encode(), bytes.fromhex(p[2]), int(p[1]))
    return p[4] + "$" + hashlib.pbkdf2_hmac("sha256", h1, bytes.fromhex(p[4]), int(p[3])).hex()

def md5_resp(ch, pw):
    pw = "".join(c if ord(c) < 256 else "." for c in pw)
    return ch + "-" + hashlib.md5((ch + "-" + pw).encode("utf_16_le")).hexdigest()

def session_xml(sid="0000000000000000", challenge="", block=0, rights=""):
    return (f'<?xml version="1.0" encoding="utf-8"?><SessionInfo><SID>{sid}</SID><Challenge>{challenge}</Challenge>'
            f'<BlockTime>{block}</BlockTime><Users><User>other</User><User last="1">{USER}</User></Users>'
            f'<Rights>{rights}</Rights></SessionInfo>')

RIGHTS = "<Name>Dial</Name><Access>2</Access><Name>App</Name><Access>2</Access><Name>HomeAuto</Name><Access>2</Access><Name>BoxAdmin</Name><Access>2</Access><Name>Phone</Name><Access>2</Access><Name>NAS</Name><Access>2</Access>"

SERVICES = [("DeviceInfo", 1, "deviceinfo"), ("DeviceConfig", 1, "deviceconfig"), ("LANConfigSecurity", 1, "lanconfigsecurity"),
            ("Hosts", 1, "hosts"), ("WLANConfiguration", 1, "wlanconfig1"), ("WLANConfiguration", 2, "wlanconfig2"),
            ("WLANConfiguration", 3, "wlanconfig3"), ("X_AVM-DE_TAM", 1, "x_tam"), ("X_VoIP", 1, "x_voip"),
            ("X_AVM-DE_OnTel", 1, "x_contact"), ("Layer3Forwarding", 1, "layer3forwarding"), ("WANIPConnection", 1, "wanipconnection1"),
            ("X_AVM-DE_Homeauto", 1, "x_homeauto"), ("Time", 1, "time"),
            ("X_AVM-DE_HostFilter", 1, "x_hostfilter"), ("UserInterface", 1, "userif")]

HOSTS = {"2A:B3:66:30:08:87": ("192.168.178.24", "PC-Test", 1), "2A:B3:66:30:08:88": ("192.168.178.25", "Handy", 0)}

def tr64desc():
    parts = []
    for name, n, url in SERVICES:
        parts.append(f"<service><serviceType>urn:dslforum-org:service:{name}:1</serviceType>"
                     f"<serviceId>urn:{name}-com:serviceId:{name}{n}</serviceId><controlURL>/upnp/control/{url}</controlURL>"
                     f"<eventSubURL>/upnp/control/{url}</eventSubURL><SCPDURL>/{url}SCPD.xml</SCPDURL></service>")
    a, b = "".join(parts[:7]), "".join(parts[7:])
    return ('<?xml version="1.0"?><root xmlns="urn:dslforum-org:device-1-0"><device><deviceType>urn:dslforum-org:device:InternetGatewayDevice:1</deviceType>'
            f'<serviceList>{a}</serviceList><deviceList><device><serviceList>{b}</serviceList></device></deviceList></device></root>')

def x(v):  # xml escape
    return html.escape(str(v), quote=False)

def soap_resp(action, stype, outs, header=""):
    body = "".join(f"<{k}>{x(v)}</{k}>" for k, v in outs)
    return ('<?xml version="1.0"?><s:Envelope xmlns:s="http://schemas.xmlsoap.org/soap/envelope/" s:encodingStyle="http://schemas.xmlsoap.org/soap/encoding/">'
            f'{header}<s:Body><u:{action}Response xmlns:u="{stype}">{body}</u:{action}Response></s:Body></s:Envelope>')

def soap_fault(code, desc, header=""):
    return ('<?xml version="1.0"?><s:Envelope xmlns:s="http://schemas.xmlsoap.org/soap/envelope/" s:encodingStyle="http://schemas.xmlsoap.org/soap/encoding/">'
            f'{header}<s:Body><s:Fault><faultcode>s:Client</faultcode><faultstring>UPnPError</faultstring><detail>'
            f'<UPnPError xmlns="urn:dslforum-org:control-1-0"><errorCode>{code}</errorCode><errorDescription>{desc}</errorDescription>'
            '</UPnPError></detail></s:Fault></s:Body></s:Envelope>')

def tag(xml, t):
    m = re.search(r"<" + re.escape(t) + r">(.*?)</" + re.escape(t) + ">", xml, re.S)
    return html.unescape(m.group(1)) if m else None

NO_AUTH = {"GetSecurityPort", "X_AVM-DE_GetUserList"}

class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    def log_message(self, fmt, *a): log("HTTP " + (fmt % a))

    def send(self, code, body, ctype="text/xml; charset=utf-8", headers=None):
        b = body.encode("utf-8") if isinstance(body, str) else body
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(b)))
        for k, v in (headers or {}).items(): self.send_header(k, v)
        self.end_headers(); self.wfile.write(b)

    def body(self):
        n = int(self.headers.get("Content-Length", 0) or 0)
        return self.rfile.read(n) if n else b""

    def form(self, raw):
        q = parse_qs(raw.decode("utf-8", "replace"), keep_blank_values=True)
        return {k: v[0] for k, v in q.items()}

    def do_GET(self): self.route("GET")
    def do_POST(self): self.route("POST")
    def do_PUT(self): self.route("PUT")

    def route(self, method):
        u = urlparse(self.path); qs = {k: v[0] for k, v in parse_qs(u.query, keep_blank_values=True).items()}
        raw = self.body() if method in ("POST", "PUT") else b""
        port = self.server.server_address[1]
        log(f"{method} :{port} {self.path} {raw[:300]!r}")
        if port == 49000:
            return self.tr64(u.path, method, raw, qs)
        p = u.path
        if p == "/login_sid.lua":
            f = self.form(raw) if method == "POST" else {}
            v2 = qs.get("version") == "2"
            if "logout" in f:
                STATE["sids"].discard(f.get("sid")); return self.send(200, session_xml())
            if "sid" in f and "response" not in f:
                return self.send(200, session_xml(f["sid"], "", 0, RIGHTS) if f["sid"] in STATE["sids"] else session_xml())
            if "response" in f:
                ok = False
                if f.get("username") == USER:
                    if "$" in f["response"] and v2 and STATE["pbkdf2_challenge"]:
                        ok = f["response"] == pbkdf2_resp(STATE["pbkdf2_challenge"], PASSWORD)
                    elif "$" not in f["response"] and STATE["md5_challenge"]:
                        ok = f["response"] == md5_resp(STATE["md5_challenge"], PASSWORD)
                    STATE["last_login"] = "pbkdf2" if "$" in f["response"] else "md5"
                log(f"login attempt user={f.get('username')} v2={v2} ok={ok}")
                if ok:
                    sid = os.urandom(8).hex(); STATE["sids"].add(sid)
                    return self.send(200, session_xml(sid, "", 0, RIGHTS))
                return self.send(200, session_xml("0000000000000000", "x", 0))
            if v2 and not STATE.get("force_md5"):
                STATE["pbkdf2_challenge"] = "2$10000$" + os.urandom(16).hex() + "$2000$" + os.urandom(16).hex()
                return self.send(200, session_xml("0000000000000000", STATE["pbkdf2_challenge"]))
            STATE["md5_challenge"] = os.urandom(4).hex()
            return self.send(200, session_xml("0000000000000000", STATE["md5_challenge"]))
        if p == "/mock/force_md5":
            STATE["force_md5"] = True; return self.send(200, "ok", "text/plain")
        if p == "/mock/soapcount":
            return self.send(200, str(STATE.get("soap", 0)), "text/plain")
        if p == "/mock/boxtime":   # ?t=HH:MM:SS - the box clock shows this time from now on
            h, m, s = (int(v) for v in qs.get("t", "0:0:0").split(":"))
            lt = time.localtime(); STATE["timeshift"] = (h * 3600 + m * 60 + s) - (lt.tm_hour * 3600 + lt.tm_min * 60 + lt.tm_sec)
            return self.send(200, str(STATE["timeshift"]), "text/plain")
        if p == "/mock/state":
            keys = ("wlan", "tam", "dialed", "dialphone", "wol", "wanblock", "tam_read", "onoff", "hkr", "boost", "switch")
            return self.send(200, json.dumps({k: STATE.get(k) for k in keys}, default=str), "application/json")
        if p == "/mock/last_login":
            return self.send(200, STATE.get("last_login", ""), "text/plain")
        if p == "/jason_boxinfo.xml":
            return self.send(200, '<j:BoxInfo xmlns:j="http://jason.avm.de/updatecheck/"><j:Name>FRITZ!Box 7590 AX</j:Name><j:HW>256</j:HW><j:Version>256.08.20</j:Version><j:Revision>123</j:Revision><j:Serial>ABCDEF</j:Serial><j:OEM>avm</j:OEM><j:Lang>de</j:Lang><j:Annex>B</j:Annex></j:BoxInfo>')
        if p == "/cgi-bin/system_status":
            return self.send(200, "<html><body>FRITZ!Box 7590 AX-B-010203-040506-123456-170777-0-256.08.20-123-avm</body></html>", "text/html")
        # everything else needs a valid SID
        sid = qs.get("sid")
        if sid is None and method == "POST" and raw and not raw.startswith(b"--"):
            sid = self.form(raw).get("sid")
        auth = self.headers.get("Authorization", "")
        if auth.startswith("AVM-SID "): sid = auth[8:]
        if p == "/cgi-bin/firmwarecfg":
            m = re.search(rb'name="sid"\r\n\r\n([0-9a-f]+)\r\n', raw)
            sid = m.group(1).decode() if m else None
            first_is_sid = raw.split(b"\r\n")[1].startswith(b'Content-Disposition: form-data; name="sid"')
            if sid not in STATE["sids"] or not first_is_sid: return self.send(403, "forbidden")
            if b'name="ConfigExport"' in raw and b'name="ImportExportPassword"\r\n\r\nexportpw' in raw:
                return self.send(200, b"**** FRITZ!Box 7590 CONFIGURATION EXPORT\nPassword=$$$x\n**** END OF EXPORT ****\n", "application/octet-stream",
                                 {"Content-Disposition": 'attachment; filename="FRITZ.Box.export"'})
            if b'name="PhonebookImportFile"' in raw:
                return self.send(200, "<html>FRITZ!Box Telefonbuch wiederhergestellt</html>", "text/html")
            return self.send(200, "<html>Fehler</html>", "text/html")
        if sid not in STATE["sids"]:
            if p.startswith("/webservices/") or p.startswith("/api/"): return self.send(403, "Forbidden", "text/plain")
            return self.send(200, json.dumps({"sid": "0000000000000000", "pid": "login"}), "application/json")
        if p == "/webservices/homeautoswitch.lua":
            return self.aha(qs)
        if p == "/data.lua":
            f = self.form(raw)
            if f.get("page") == "boxname":
                if "boxname" in f: STATE["boxname"] = f["boxname"]
                return self.send(200, json.dumps({"data": {"boxname": STATE["boxname"]}, "sid": sid}), "application/json")
            if f.get("page") == "kids_blacklist":
                if "urllist" in f: STATE["blacklist"] = [l for l in f["urllist"].split("\r\n") if l]
                lst = [{"_node": f"url{i}", "url": u} for i, u in enumerate(STATE["blacklist"])]
                return self.send(200, json.dumps({"data": {"list": lst, "listcount": len(lst), "listtype": "black"}, "sid": sid}), "application/json")
            return self.send(200, json.dumps({"data": {}, "sid": sid}), "application/json")
        if p == "/query.lua":
            return self.send(200, json.dumps({"CPUTEMP": "55,54,53"}), "application/json")
        if p.startswith("/api/v0/"):
            if p == "/api/v0/generic/vpn" and method == "GET":
                return self.send(200, json.dumps({"connection": [{"UID": "vpn1", "name": "Office", "activated": "1", "connected": "0", "remoteAddress": "1.2.3.4"}]}), "application/json")
            if p.startswith("/api/v0/smarthome/overview/units/") and method == "PUT":
                STATE["last_put"] = (p, raw.decode()); return self.send(200, "", "application/json")
            if p == "/api/v0/smarthome/overview/units":
                return self.send(200, json.dumps([{"UID": "11630 0015376-1", "name": "Steckdose"}]), "application/json")
            if p.startswith("/api/v0/generic/vpn/connection/") and method == "PUT":
                STATE["last_put"] = (p, raw.decode()); return self.send(200, "", "application/json")
            return self.send(404, json.dumps([{"code": 404}]), "application/json")
        if p == "/devicehostlist.lua":
            return self.send(200, "<List><Item><Index>1</Index><IPAddress>192.168.178.24</IPAddress><MACAddress>2A:B3:66:30:08:87</MACAddress><Active>1</Active><HostName>PC-Test</HostName><InterfaceType/><X_AVM-DE_Port>0</X_AVM-DE_Port></Item><Item><Index>2</Index><IPAddress>192.168.178.25</IPAddress><MACAddress>2A:B3:66:30:08:88</MACAddress><Active>0</Active><HostName>Handy</HostName></Item></List>")
        return self.send(404, "not found", "text/plain")

    def aha(self, qs):
        cmd = qs.get("switchcmd"); ain = qs.get("ain", "")
        if cmd == "getswitchlist": return self.send(200, "087610000434,116570149876\n", "text/plain")
        if cmd in ("setswitchon", "setswitchoff"):
            if ain != "08761 0000434": return self.send(400, "", "text/plain")
            STATE["switch"] = 1 if cmd == "setswitchon" else 0; return self.send(200, f"{STATE['switch']}\n", "text/plain")
        if cmd == "setsimpleonoff": STATE.setdefault("onoff", []).append(qs.get("onoff")); return self.send(200, "", "text/plain")
        if cmd == "getswitchstate": return self.send(200, f"{STATE['switch']}\n", "text/plain")
        if cmd == "getswitchpower": return self.send(200, "inval\n", "text/plain")
        if cmd == "gettemperature": return self.send(200, "285\n", "text/plain")
        if cmd == "gethkrtsoll": return self.send(200, "253\n", "text/plain")
        if cmd == "gethkrkomfort": return self.send(200, "44\n", "text/plain")
        if cmd == "gethkrabsenk": return self.send(200, "32\n", "text/plain")
        if cmd == "sethkrboost": STATE["boost"] = qs.get("endtimestamp"); return self.send(200, f"{qs.get('endtimestamp')}\n", "text/plain")
        if cmd == "sethkrtsoll": STATE["hkr"] = qs.get("param"); return self.send(200, "\n", "text/plain")
        if cmd == "getdevicelistinfos":
            return self.send(200, '<devicelist version="1"><device identifier="08761 0000434" id="17" functionbitmask="896" fwversion="03.33" manufacturer="AVM" productname="FRITZ!DECT 200"><present>1</present><name>Steckdose</name><switch><state>1</state><mode>auto</mode><lock>0</lock><devicelock>0</devicelock></switch><powermeter><power>12340</power><energy>707</energy><voltage>230252</voltage></powermeter><temperature><celsius>285</celsius><offset>0</offset></temperature></device><device identifier="09995 0000645" id="18" functionbitmask="320" fwversion="05.16" manufacturer="AVM" productname="FRITZ!DECT 301"><present>1</present><name>Heizung Bad</name><battery>80</battery><batterylow>0</batterylow><temperature><celsius>205</celsius><offset>0</offset></temperature><hkr><tist>41</tist><tsoll>42</tsoll><komfort>44</komfort><absenk>32</absenk><lock>0</lock></hkr></device><group identifier="65:3A:18-900" id="900" functionbitmask="512" fwversion="1.0" manufacturer="AVM" productname=""><present>1</present><name>Gruppe</name><switch><state>1</state><mode>auto</mode><lock/><devicelock/></switch><groupinfo><masterdeviceid>0</masterdeviceid><members>17</members></groupinfo></group></devicelist>')
        return self.send(400, "", "text/plain")

    def tr64(self, path, method, raw, qs):
        if path == "/tr64desc.xml": return self.send(200, tr64desc())
        if path.startswith("/calllist.lua"):
            if qs.get("sid") != "tr64sid": return self.send(403, "", "text/plain")
            if qs.get("type") == "csv": return self.send(200, "sep=;\nTyp;Datum;Name\n1;01.12.26 10:00;Max\n", "text/csv")
            return self.send(200, '<?xml version="1.0"?><root><timestamp>1</timestamp><Call><Id>2</Id><Type>1</Type><Caller>0271123</Caller><Called>SIP: 555</Called><Name>Müller</Name><Device>Mobilteil 1</Device><Port>10</Port><Date>01.12.26 10:00</Date><Duration>0:02</Duration><Count/><Path/></Call><Call><Id>1</Id><Type>3</Type><Caller>SIP: 555</Caller><Called>0123</Called><Name/><Date>30.11.26 09:00</Date><Duration>0:01</Duration></Call></root>')
        if path.startswith("/callbarring.lua"):
            c = "".join(f"<contact><category/><person><realName>{x(n)}</realName></person><telephony><number type=\"home\" prio=\"1\">{x(num)}</number></telephony><uniqueid>{uid}</uniqueid></contact>" for uid, n, num in STATE["barring"])
            return self.send(200, f'<?xml version="1.0"?><phonebooks><phonebook name="Sperrliste">{c}</phonebook></phonebooks>')
        if not path.startswith("/upnp/control/"): return self.send(404, "", "text/plain")
        xml = raw.decode("utf-8")
        STATE["soap"] = STATE.get("soap", 0) + 1
        sa = self.headers.get("SOAPACTION", "").strip('"')
        stype, action = sa.split("#")
        # --- content level auth ---
        if action not in NO_AUTH:
            if "<h:ClientAuth" in xml:
                nonce, auth, uid, realm = tag(xml, "Nonce"), tag(xml, "Auth"), tag(xml, "UserID"), tag(xml, "Realm")
                secret = hashlib.md5(f"{uid}:{REALM}:{PASSWORD}".encode()).hexdigest()
                expect = hashlib.md5(f"{secret}:{nonce}".encode()).hexdigest()
                if nonce != STATE["nonce"] or auth != expect or uid != USER:
                    log(f"TR64 auth FAIL nonce_ok={nonce == STATE['nonce']} auth_ok={auth == expect} uid={uid}")
                    STATE["nonce"] = os.urandom(8).hex().upper()
                    hdr = f'<s:Header><h:Challenge xmlns:h="http://soap-authentication.org/digest/2001/10/" s:mustUnderstand="1"><Status>Unauthenticated</Status><Nonce>{STATE["nonce"]}</Nonce><Realm>{REALM}</Realm></h:Challenge></s:Header>'
                    return self.send(500, soap_fault(503, "Auth. failed", hdr))
            else:
                STATE["nonce"] = os.urandom(8).hex().upper()
                hdr = f'<s:Header><h:Challenge xmlns:h="http://soap-authentication.org/digest/2001/10/" s:mustUnderstand="1"><Status>Unauthenticated</Status><Nonce>{STATE["nonce"]}</Nonce><Realm>{REALM}</Realm></h:Challenge></s:Header>'
                return self.send(500, soap_fault(503, "Auth. failed", hdr))
            STATE["nonce"] = os.urandom(8).hex().upper()
        hdr = f'<s:Header><h:NextChallenge xmlns:h="http://soap-authentication.org/digest/2001/10/" s:mustUnderstand="1"><Status>Authenticated</Status><Nonce>{STATE["nonce"]}</Nonce><Realm>{REALM}</Realm></h:NextChallenge></s:Header>' if action not in NO_AUTH else ""
        a = lambda k: tag(xml, k)
        ok = lambda outs=(): self.send(200, soap_resp(action, stype, outs, hdr))
        svc = path.rsplit("/", 1)[1]
        if action == "GetSecurityPort": return ok([("NewSecurityPort", 49443)])
        if action == "X_AVM-DE_GetUserList": return ok([("NewX_AVM-DE_UserList", f'<List><Username last_user="0">other</Username><Username last_user="1">{USER}</Username></List>')])
        if svc == "deviceinfo" and action == "GetInfo": return ok([("NewManufacturerName", "AVM"), ("NewModelName", "FRITZ!Box 7590 AX"), ("NewSoftwareVersion", "256.08.20"), ("NewUpTime", 4711), ("NewDescription", "Test & <Box>")])
        if svc == "deviceconfig" and action == "X_AVM-DE_CreateUrlSID": return ok([("NewX_AVM-DE_UrlSID", "sid=" + (sorted(STATE["sids"]) or ["1234567890abcdef"])[0])])
        if svc.startswith("wlanconfig"):
            n = int(svc[-1])
            if action == "GetInfo": return ok([("NewEnable", STATE["wlan"][n]), ("NewStatus", "Up"), ("NewSSID", f"WLAN{n}"), ("NewBeaconType", "11i")])
            if action == "SetEnable": STATE["wlan"][n] = int(a("NewEnable")); return ok()
            if action == "X_AVM-DE_GetWLANExtInfo": return ok([("NewX_AVM-DE_APEnabled", 1), ("NewX_AVM-DE_APType", "guest" if n == 3 else "normal")])
            if action == "GetSecurityKeys": return ok([("NewKeyPassphrase", "pass<&>word")])
        if svc == "x_tam":
            if action == "GetInfo":
                i = int(a("NewIndex"))
                if i not in STATE["tam"]: return self.send(500, soap_fault(713, "Invalid array index", hdr))
                return ok([("NewEnable", STATE["tam"][i]), ("NewName", f"AB{i}")])
            if action == "SetEnable": STATE["tam"][int(a("NewIndex"))] = int(a("NewEnable")); return ok()
            if action == "GetList": return ok([("NewTAMList", "<List><TAMRunning>1</TAMRunning><Item><Index>0</Index><Display>1</Display><Enable>1</Enable><Name>Anrufbeantworter</Name></Item><Item><Index>1</Index><Display>0</Display><Enable>0</Enable><Name></Name></Item></List>")])
        if svc == "x_voip":
            if action == "X_AVM-DE_GetNumbers": return ok([("NewNumberList", "<List><Item><Number>0123456</Number><Type>eVoIP</Type><Index>0</Index><Name>VoiceOverIP1</Name></Item><Item><Number>456789</Number><Type>eISDN</Type><Index>0</Index><Name>ISDN1</Name></Item></List>")])
            if action == "X_AVM-DE_DialNumber": STATE["dialed"].append(a("NewX_AVM-DE_PhoneNumber")); return ok()
            if action == "X_AVM-DE_DialHangup": STATE["dialed"].append("HANGUP"); return ok()
            if action == "X_AVM-DE_GetPhonePort":
                names = {1: "FON1: Telefon", 2: "DECT: Mobilteil 1", 3: "ISDN: Alle"}
                i = int(a("NewIndex"))
                if i not in names: return self.send(500, soap_fault(713, "Invalid array index", hdr))
                return ok([("NewX_AVM-DE_PhoneName", names[i])])
            if action == "X_AVM-DE_DialSetConfig": STATE["dialphone"] = a("NewX_AVM-DE_PhoneName"); return ok()
        if svc == "x_contact":
            if action == "GetCallList": return ok([("NewCallListURL", "http://127.0.0.1:49000/calllist.lua?sid=tr64sid")])
            if action == "GetCallBarringList": return ok([("NewPhonebookURL", "http://127.0.0.1:49000/callbarring.lua?sid=tr64sid")])
            if action == "SetCallBarringEntry":
                d = a("NewPhonebookEntryData"); uid = str(100 + len(STATE["barring"]))
                STATE["barring"].append((uid, tag(d, "realName"), re.search(r"<number[^>]*>(.*?)</number>", d).group(1)))
                return ok([("NewPhonebookEntryUniqueID", uid)])
            if action == "DeleteCallBarringEntryUID":
                STATE["barring"] = [b for b in STATE["barring"] if b[0] != a("NewPhonebookEntryUniqueID")]; return ok()
        if svc == "layer3forwarding":
            if action == "GetDefaultConnectionService": return ok([("NewDefaultConnectionService", "1.WANPPPConnection.1")])
            if action == "GetForwardNumberOfEntries": return ok([("NewForwardNumberOfEntries", len(STATE["routes"]))])
            if action == "GetGenericForwardingEntry":
                i = int(a("NewForwardingIndex")); r = STATE["routes"][i]
                return ok([("NewEnable", r[3]), ("NewStatus", "Enabled"), ("NewType", "Host"), ("NewDestIPAddress", r[0]), ("NewDestSubnetMask", r[1]), ("NewSourceIPAddress", "0.0.0.0"), ("NewSourceSubnetMask", "0.0.0.0"), ("NewGatewayIPAddress", r[2]), ("NewInterface", ""), ("NewForwardingMetric", 0)])
            if action == "AddForwardingEntry": STATE["routes"].append([a("NewDestIPAddress"), a("NewDestSubnetMask"), a("NewGatewayIPAddress"), 1]); return ok()
            if action == "DeleteForwardingEntry": STATE["routes"] = [r for r in STATE["routes"] if not (r[0] == a("NewDestIPAddress") and r[1] == a("NewDestSubnetMask"))]; return ok()
            if action == "SetForwardingEntryEnable":
                for r in STATE["routes"]:
                    if r[0] == a("NewDestIPAddress"): r[3] = int(a("NewEnable"))
                return ok()
        if svc == "wanipconnection1":
            if action == "GetExternalIPAddress": return ok([("NewExternalIPAddress", "203.0.113.7")])
            if action == "GetStatusInfo": return ok([("NewConnectionStatus", "Connected"), ("NewLastConnectionError", "ERROR_NONE"), ("NewUptime", 123)])
            if action == "ForceTermination": return ok()
        if svc == "hosts":
            if action == "X_AVM-DE_GetHostListPath": return ok([("NewX_AVM-DE_HostListPath", "/devicehostlist.lua?sid=tr64sid")])
            if action == "X_AVM-DE_WakeOnLANByMACAddress": STATE["wol"] = a("NewMACAddress"); return ok()
            if action == "GetSpecificHostEntry":
                h = HOSTS.get(a("NewMACAddress"))
                if not h: return self.send(500, soap_fault(714, "NoSuchEntryInArray", hdr))
                return ok([("NewIPAddress", h[0]), ("NewAddressSource", "DHCP"), ("NewLeaseTimeRemaining", 0), ("NewInterfaceType", "Ethernet"), ("NewActive", h[2]), ("NewHostName", h[1])])
        if svc == "x_hostfilter":
            if action == "DisallowWANAccessByIP": STATE.setdefault("wanblock", {})[a("NewIPv4Address")] = int(a("NewDisallow")); return ok()
            if action == "GetWANAccessByIP":
                d = STATE.setdefault("wanblock", {}).get(a("NewIPv4Address"), 0)
                return ok([("NewDisallow", d), ("NewWANAccess", "denied" if d else "granted")])
        if svc == "time" and action == "GetInfo":
            now = time.localtime(time.time() + STATE.get("timeshift", 0))
            return ok([("NewNTPServer1", "ntp.fritz.box"), ("NewCurrentLocalTime", time.strftime("%Y-%m-%dT%H:%M:%S+01:00", now))])
        if svc == "userif" and action == "GetInfo":
            return ok([("NewUpgradeAvailable", 1), ("NewPasswordRequired", 0), ("NewX_AVM-DE_Version", "256.08.30"), ("NewX_AVM-DE_UpdateState", "Stopped")])
        if svc == "x_tam":
            if action == "GetMessageList": return ok([("NewURL", "http://127.0.0.1:49000/tammessages.lua?sid=tr64sid")])
            if action == "MarkMessage": STATE.setdefault("tam_read", []).append(int(a("NewMessageIndex"))); return ok()
        if svc == "x_voip" and action == "X_AVM-DE_DialGetConfig": return ok([("NewX_AVM-DE_PhoneName", STATE.get("dialphone", "FON1: Telefon"))])
        if svc == "x_contact":
            if action == "GetPhonebookList": return ok([("NewPhonebookList", "0")])
            if action == "GetPhonebook": return ok([("NewPhonebookName", "Telefonbuch"), ("NewPhonebookExtraID", ""), ("NewPhonebookURL", "http://127.0.0.1:49000/phonebook.lua?sid=tr64sid")])
        return self.send(500, soap_fault(401, "Invalid Action", hdr))

    def handle_one_request(self):
        try: super().handle_one_request()
        except Exception as e: log("EXC " + repr(e))

# The /devicehostlist.lua in the TR-064 port is served by the web handler logic: route it
_orig_tr64 = Handler.tr64
def _tr64(self, path, method, raw, qs):
    if path.startswith("/tammessages.lua"):
        new = lambda i: "0" if i in STATE.get("tam_read", []) else "1"
        return self.send(200, f'<?xml version="1.0"?><Root><Message><Index>1</Index><Tam>0</Tam><Called>555</Called><Date>03.12.26 16:02</Date><Duration>0:01</Duration><Inbook>1</Inbook><Name>Müller</Name><New>{new(1)}</New><Number>0271999</Number><Path>/download.lua?path=/data/tam/rec/rec.0.001</Path></Message><Message><Index>0</Index><Tam>0</Tam><Called>555</Called><Date>02.12.26 09:15</Date><Duration>0:00</Duration><Inbook>0</Inbook><Name></Name><New>{new(0)}</New><Number>0151777</Number><Path>/download.lua?path=/data/tam/rec/rec.0.000</Path></Message></Root>')
    if path.startswith("/download.lua"):
        return self.send(200, b"RIFF\x24\x00\x00\x00WAVEfmt mock-audio", "audio/x-wav")
    if path.startswith("/phonebook.lua"):
        return self.send(200, '<?xml version="1.0"?><phonebooks><phonebook name="Telefonbuch"><contact><category>0</category><person><realName>Müller, Hans</realName></person><telephony><number type="home" prio="1">0271 999</number><number type="mobile">+49 151 777</number></telephony><uniqueid>1</uniqueid></contact></phonebook></phonebooks>')
    if path.startswith("/devicehostlist.lua"):
        return self.send(200, "<List><Item><Index>1</Index><IPAddress>192.168.178.24</IPAddress><MACAddress>2A:B3:66:30:08:87</MACAddress><Active>1</Active><HostName>PC-Test</HostName><InterfaceType/><X_AVM-DE_Port>0</X_AVM-DE_Port><X_AVM-DE_URLParameters>a=1</X_AVM-DE_URLParameter></Item><Item><Index>2</Index><IPAddress>192.168.178.25</IPAddress><MACAddress>2A:B3:66:30:08:88</MACAddress><Active>0</Active><HostName>Handy</HostName></Item></List>")
    return _orig_tr64(self, path, method, raw, qs)
Handler.tr64 = _tr64

def callmonitor():
    s = socket.socket(); s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    s.bind(("127.0.0.1", 1012)); s.listen(1)
    while True:
        c, _ = s.accept()
        time.sleep(0.5)
        c.sendall(b"03.12.26 16:00:01;RING;0;0271999;555;SIP0;\r\n03.12.26 16:00:05;CONNECT;0;10;0271999;\r\n03.12.26 16:01:")
        time.sleep(0.3)
        c.sendall(b"00;DISCONNECT;0;55;\r\n")
        time.sleep(5); c.close()

if __name__ == "__main__":
    for port in (8080, 49000):
        srv = ThreadingHTTPServer(("127.0.0.1", port), Handler)
        threading.Thread(target=srv.serve_forever, daemon=True).start()
    threading.Thread(target=callmonitor, daemon=True).start()
    log("mock started")
    while True: time.sleep(1)
