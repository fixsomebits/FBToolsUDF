; SPDX-License-Identifier: GPL-3.0-or-later
; Test script for FBToolsUDF against the FRITZ!Box simulator (mockfritz.py) under Wine
#include "..\FBToolsUDF.au3"

Global $g_iPass = 0, $g_iFail = 0
Global $g_hLog = FileOpen("C:\fb_test.log", 2 + 128)

Func T($sName, $bOk, $sInfo = "")
	If $bOk Then
		$g_iPass += 1
		FileWriteLine($g_hLog, "PASS  " & $sName)
	Else
		$g_iFail += 1
		FileWriteLine($g_hLog, "FAIL  " & $sName & "  -> " & $sInfo & "  [LastError: " & _FSBFB_GetLastError() & "]")
	EndIf
EndFunc   ;==>T

_FSBFB_SetLog($FSBFB_LOG_DEBUG, False, "C:\fsbfb_udf.log")

; ---------------- Offline: crypto test vectors ----------------
Local $sR = _FSBFB_CalcResponsePBKDF2("2$10000$5A1711$2000$5A1722", "1example!")
T("PBKDF2 AVM vector (docs 2021)", $sR = "5A1722$1798a1672bca7c6463d6b245f82b53703b0f50813401b03e4045a5861e689adb", $sR)
$sR = _FSBFB_CalcResponseMD5("1234567z", ChrW(228) & "bc")
T("MD5 AVM vector (umlaut)", $sR = "1234567z-9e224a41eeefa284df7bb0f26c2913e2", $sR)
Local $sSecret = __FSBFB_MD5Hex(StringToBinary("admin:F!Box SOAP-Auth:gurkensalat", 4))
Local $sAuth = __FSBFB_MD5Hex(StringToBinary($sSecret & ":F758BE72FB999CEA", 4))
T("TR-064 content auth AVM vector", $sAuth = "b4f67585f22b0af7c4615db5a18faa14", $sAuth)
T("UrlEncode", _FSBFB_UrlEncode("a b&c=" & ChrW(228) & "/") = "a%20b%26c%3D%C3%A4%2F", _FSBFB_UrlEncode("a b&c=" & ChrW(228) & "/"))
T("UrlDecode", _FSBFB_UrlDecode("a+b%26c%3D%C3%A4%2F") = "a b&c=" & ChrW(228) & "/", _FSBFB_UrlDecode("a+b%26c%3D%C3%A4%2F"))
T("XmlUnescape", __FSBFB_XmlUnescape("&lt;a&gt;&amp;amp;&#228;&#x41;") = "<a>&amp;" & ChrW(228) & "A")
T("XmlGet selfclosing", __FSBFB_XmlGet("<x><a/><b>1</b></x>", "a") = "" And @error = 0)
T("XmlGet tolerant", __FSBFB_XmlGet("<X_URLParameters>t=1</X_URLParameter>", "X_URLParameters") = "t=1", __FSBFB_XmlGet("<X_URLParameters>t=1</X_URLParameter>", "X_URLParameters"))
T("NormMAC", __FSBFB_NormMAC("2a-b3-66-30-08-87") = "2A:B3:66:30:08:87", __FSBFB_NormMAC("2a-b3-66-30-08-87"))
T("HKR conversion", _FSBFB_AHA_HkrToCelsius(41) = 20.5 And _FSBFB_AHA_HkrToCelsius(253) = "OFF" And _FSBFB_AHA_CelsiusToHkr("21,5") = 43 And _FSBFB_AHA_CelsiusToHkr(30) = 56)
T("JsonGet", __FSBFB_JsonGet('{"a":{"name":"x\"y\u00e4"},"n":5}', "name") = 'x"y' & ChrW(228) And __FSBFB_JsonGet('{"n":5}', "n") = "5")
T("Bool", __FSBFB_Bool("on") = 1 And __FSBFB_Bool("abc") = 0 And __FSBFB_Bool(True) = 1 And __FSBFB_Bool(0) = 0)

; ---------------- Online against simulator ----------------
Local $sPw = "geheim" & ChrW(228) & ChrW(8364) & "!"
Local $h = _FSBFB_Open("127.0.0.1", "", $sPw, False, 8080)
T("Open", $h = 1, $h)

Local $aInfo = _FSBFB_GetBoxInfoXML()
T("BoxInfoXML", _FSBFB_GetValue($aInfo, "Name") = "FRITZ!Box 7590 AX", _FSBFB_ArrayToString($aInfo))
Local $aSS = _FSBFB_GetSystemStatus()
T("SystemStatus model with hyphen", _FSBFB_GetValue($aSS, "Model") = "FRITZ!Box 7590 AX" And _FSBFB_GetValue($aSS, "Firmware") = "256.08.20", _FSBFB_ArrayToString($aSS))

Local $sSID = _FSBFB_Login()
T("Login PBKDF2 (user automatic)", StringLen($sSID) = 16 And @error = 0, $sSID)
T("Rights read", _FSBFB_HasRight("BoxAdmin", 2) And _FSBFB_HasRight("HomeAuto"))
T("IsLoggedIn", _FSBFB_IsLoggedIn() = 1)
Local $aUsers = _FSBFB_GetUserList()
T("UserList", UBound($aUsers) = 2 And $aUsers[1][0] = "fritz1234" And $aUsers[1][1] = 1)

; TR-064
Local $aSvc = _FSBFB_TR064_GetServices()
T("TR-064 services (incl. nested deviceList)", UBound($aSvc) = 16, UBound($aSvc))
Local $aDev = _FSBFB_GetDeviceInfo()
T("TR-064 DeviceInfo with content auth", _FSBFB_GetValue($aDev, "NewModelName") = "FRITZ!Box 7590 AX", _FSBFB_ArrayToString($aDev))
T("TR-064 entities in response", _FSBFB_GetValue($aDev, "Description") = "Test & <Box>", _FSBFB_GetValue($aDev, "Description"))
T("TR-064 follow-up call with NextChallenge nonce", _FSBFB_GetFirmwareVersion(True) = "08.20", _FSBFB_GetFirmwareVersion(True))
; deliberately corrupt the nonce -> UDF must re-authenticate
__FSBFB_SSet($__FSBFB_S_NONCE, "DEADBEEFDEADBEEF")
T("TR-064 expired nonce is renewed", _FSBFB_GetExternalIP() = "203.0.113.7", _FSBFB_GetLastError())
T("TR-064 WAN service fallback to WANIPConnection", _FSBFB_IsInternetConnected())
_FSBFB_TR064_Call("DeviceInfo1", "DoesNotExist")
T("TR-064 error 401 -> @error/@extended", @error = $FSBFB_ERR_TR064 And @extended = 401)
_FSBFB_TR064_Call("NichtVorhanden1", "GetInfo")
T("TR-064 service missing", @error = $FSBFB_ERR_NOSERVICE)

T("WLAN count", _FSBFB_WLAN_GetCount() = 3)
T("Guest WLAN index via APType", _FSBFB_WLAN_GetGuestIndex() = 3)
T("Guest WLAN switch on", _FSBFB_GuestWLAN_SetEnable(True) = 1 And _FSBFB_WLAN_GetEnable(3) = 1)
T("WLAN password (XML special characters)", _FSBFB_WLAN_GetPassword(1) = "pass<&>word", _FSBFB_WLAN_GetPassword(1))

T("TAM state 1 off", _FSBFB_TAM_GetState(1) = 0)
_FSBFB_TAM_SetState(1, True)
T("TAM switch on", _FSBFB_TAM_GetState(1) = 1)
T("TAM invalid index -> 713", _FSBFB_TAM_GetState(4) = -1 And @extended = 713)
Local $aTAM = _FSBFB_TAM_GetList()
T("TAM list", UBound($aTAM) = 3 And $aTAM[1][3] = "Anrufbeantworter", _FSBFB_ArrayToString($aTAM))

Local $aNum = _FSBFB_GetNumbers()
T("Phone numbers", UBound($aNum) = 3 And $aNum[1][0] = "0123456" And $aNum[2][1] = "eISDN", _FSBFB_ArrayToString($aNum))
Local $aPorts = _FSBFB_GetPhonePorts()
T("Phone ports", UBound($aPorts) = 3 And $aPorts[1] = "DECT: Mobilteil 1", _FSBFB_ArrayToString($aPorts))
T("Dial with phone", _FSBFB_Dial("**9", "FON1: Telefon") = 1)
T("Hang up", _FSBFB_DialHangup() = 1)

Local $aCalls = _FSBFB_CallList_GetArray()
T("Call list (UTF-8)", UBound($aCalls) = 3 And $aCalls[1][6] = "M" & ChrW(252) & "ller" And $aCalls[2][1] = "3", _FSBFB_ArrayToString($aCalls))
T("Call list CSV", StringInStr(_FSBFB_CallList_Get(0, 0, True), "Typ;Datum") > 0)

Local $sUID = _FSBFB_CallBarring_Add("0900123456", "Spam & Co")
T("Add call barring", $sUID = "100", $sUID)
Local $aBar = _FSBFB_CallBarring_GetList()
T("Read call barrings", UBound($aBar) = 2 And $aBar[1][2] = "0900123456" And $aBar[1][1] = "Spam & Co", _FSBFB_ArrayToString($aBar))
T("Delete call barring by number", _FSBFB_CallBarring_DeleteNumber("0900123456") = 1 And UBound(_FSBFB_CallBarring_GetList()) = 1)

T("Add route", _FSBFB_Route_Add("10.1.1.1", "255.255.255.255", "192.168.178.2") = 1)
Local $aRt = _FSBFB_Route_List()
T("Read routes", UBound($aRt) = 2 And $aRt[1][3] = "10.1.1.1" And $aRt[1][5] = "192.168.178.2", _FSBFB_ArrayToString($aRt))
T("Disable route", _FSBFB_Route_SetEnable("10.1.1.1", "255.255.255.255", False) = 1)
$aRt = _FSBFB_Route_List()
T("Route disabled", $aRt[1][0] = "0")
T("Delete route", _FSBFB_Route_Delete("10.1.1.1") = 1 And UBound(_FSBFB_Route_List()) = 1)

Local $aHosts = _FSBFB_Hosts_GetList()
T("Host list via HostListPath", UBound($aHosts) = 3 And $aHosts[1][4] = "PC-Test" And $aHosts[2][2] = "2A:B3:66:30:08:88", _FSBFB_ArrayToString($aHosts))
T("Host list active only", UBound(_FSBFB_Hosts_GetList(True)) = 2)
T("Wake on LAN", _FSBFB_WakeOnLAN("2a-b3-66-30-08-87") = 1)
; --- Session-Cache (1.1.0) ---
_FSBFB_ClearCache()
Local $c0 = Int(__FSBFB_Http("GET", "http://127.0.0.1:8080/mock/soapcount"))
_FSBFB_GetExternalIP()
Local $c1 = Int(__FSBFB_Http("GET", "http://127.0.0.1:8080/mock/soapcount"))
_FSBFB_GetExternalIP()
Local $c2 = Int(__FSBFB_Http("GET", "http://127.0.0.1:8080/mock/soapcount"))
T("Cache: WAN service determined on 1st call (2 SOAP)", $c1 - $c0 = 2, $c1 - $c0)
T("Cache: WAN service remembered on 2nd call (1 SOAP)", $c2 - $c1 = 1, $c2 - $c1)
_FSBFB_WLAN_GetGuestIndex()
Local $c3 = Int(__FSBFB_Http("GET", "http://127.0.0.1:8080/mock/soapcount"))
T("Cache: guest WLAN index remembered (0 SOAP)", _FSBFB_WLAN_GetGuestIndex() = 3 And Int(__FSBFB_Http("GET", "http://127.0.0.1:8080/mock/soapcount")) = $c3)
_FSBFB_GetPhonePorts()
Local $c4 = Int(__FSBFB_Http("GET", "http://127.0.0.1:8080/mock/soapcount"))
Local $aPP = _FSBFB_GetPhonePorts()
T("Cache: phones remembered (0 SOAP)", UBound($aPP) = 3 And Int(__FSBFB_Http("GET", "http://127.0.0.1:8080/mock/soapcount")) = $c4)
_FSBFB_ClearCache()
Local $c5 = Int(__FSBFB_Http("GET", "http://127.0.0.1:8080/mock/soapcount"))
_FSBFB_GetExternalIP()
T("Cache: _FSBFB_ClearCache discards values", Int(__FSBFB_Http("GET", "http://127.0.0.1:8080/mock/soapcount")) - $c5 = 2)
_FSBFB_SetOption("Password", $sPw)
Local $c6 = Int(__FSBFB_Http("GET", "http://127.0.0.1:8080/mock/soapcount"))
_FSBFB_WLAN_GetGuestIndex()
T("Cache: password change clears cache", Int(__FSBFB_Http("GET", "http://127.0.0.1:8080/mock/soapcount")) > $c6)
T("Web SID via TR-064", StringLen(_FSBFB_LoginViaTR064()) = 16)

; AHA
Local $aSw = _FSBFB_AHA_GetSwitchList()
T("AHA plug list", UBound($aSw) = 2 And $aSw[0] = "087610000434", _FSBFB_ArrayToString($aSw))
T("AHA switching (AIN with spaces)", _FSBFB_AHA_SetSwitch("08761 0000434", True) = 1 And _FSBFB_AHA_GetSwitchState("08761 0000434") = 1)
_FSBFB_AHA_GetSwitchPower("08761 0000434")
T("AHA inval -> error", @error = $FSBFB_ERR_FAILED)
T("AHA temperature", _FSBFB_AHA_GetTemperature("x") = 28.5)
T("AHA HKR off", _FSBFB_AHA_GetHkrSetTemperature("x") = "OFF")
Local $aAHA = _FSBFB_AHA_GetDeviceList()
T("AHA device list", UBound($aAHA) = 4 And $aAHA[1][6] = "Steckdose" And $aAHA[1][12] = 12.34 And $aAHA[1][15] = 28.5 And $aAHA[2][17] = 21 And $aAHA[2][8] = "80" And $aAHA[3][0] = "group", _FSBFB_ArrayToString($aAHA))
; invalidate SID -> AutoRelogin
_FSBFB_SetSID("abcdefabcdefabcd")
T("AutoRelogin on expired SID (AHA 403)", _FSBFB_AHA_GetSwitchState("08761 0000434") = 1, _FSBFB_GetLastError())

; data.lua / query.lua / API
T("Read box name", _FSBFB_Web_GetBoxName() = "TestBox", _FSBFB_Web_GetBoxName())
T("Set box name (umlaut)", _FSBFB_Web_SetBoxName("B" & ChrW(252) & "ro") = 1 And _FSBFB_Web_GetBoxName() = "B" & ChrW(252) & "ro")
Local $aBL = _FSBFB_Web_FilterList_Get()
T("Read blacklist", UBound($aBL) = 2 And $aBL[1] = "b.example")
Local $aNew[3] = ["x.example", "y.example", "x.example"]
T("Set blacklist (duplicate removed)", _FSBFB_Web_FilterList_Set($aNew) = 2 And UBound(_FSBFB_Web_FilterList_Get()) = 2)
T("Clear blacklist", _FSBFB_Web_FilterList_Set("") = 0 And UBound(_FSBFB_Web_FilterList_Get()) = 0)
Local $aCPU = _FSBFB_Web_GetCPUTemperature()
T("CPU temperature", UBound($aCPU) = 3 And $aCPU[0] = "55")
Local $aVPN = _FSBFB_VPN_GetList()
T("VPN list", UBound($aVPN) = 2 And $aVPN[1][1] = "Office" And $aVPN[1][4] = "1.2.3.4", _FSBFB_ArrayToString($aVPN))
T("Switch VPN", _FSBFB_VPN_SetActive("Office", False) = 1)
T("REST SetOnOff", _FSBFB_SHRest_SetOnOff("11630 0015376-1", True) = 1)
T("REST Units", StringInStr(_FSBFB_SHRest_GetUnits(), "Steckdose") > 0)
T("REST temperature", _FSBFB_SHRest_SetTemperature("11630 0015376-1", "21,5") = 1)

; firmwarecfg
FileDelete("C:\cfg.export")
T("Config backup (multipart, sid first)", _FSBFB_Web_ExportConfig("exportpw", "C:\cfg.export") = 1 And StringInStr(FileRead("C:\cfg.export"), "CONFIGURATION EXPORT") > 0, _FSBFB_GetLastError())
T("Config backup without password rejected", _FSBFB_Web_ExportConfig("", "C:\x.export") = 0 And @error = $FSBFB_ERR_PARAM)

; Callmonitor
Local $iSock = _FSBFB_CallMonitor_Open()
T("Connect call monitor", $iSock > 0, $iSock)
Local $aEv[0][8], $hT = TimerInit()
While TimerDiff($hT) < 3000
	Local $aNewEv = _FSBFB_CallMonitor_Read($iSock)
	For $i = 0 To UBound($aNewEv) - 1
		ReDim $aEv[UBound($aEv) + 1][8]
		For $j = 0 To 7
			$aEv[UBound($aEv) - 1][$j] = $aNewEv[$i][$j]
		Next
	Next
	If UBound($aEv) >= 3 Then ExitLoop
	Sleep(100)
WEnd
_FSBFB_CallMonitor_Close($iSock)
T("Call monitor events (also across packet boundaries)", UBound($aEv) = 3 And $aEv[0][1] = "RING" And $aEv[0][3] = "0271999" And $aEv[2][1] = "DISCONNECT" And $aEv[2][3] = "55" And $aEv[2][0] = "03.12.26 16:01:00", _FSBFB_ArrayToString($aEv))

; Logout
T("Logout", _FSBFB_Logout() = 1 And _FSBFB_GetSID() = "0000000000000000")

T("Last login was PBKDF2", __FSBFB_Http("GET", "http://127.0.0.1:8080/mock/last_login") = "pbkdf2")
; MD5 login (box without PBKDF2): from now on the simulator answers with an MD5 challenge, password contains euro sign (> 255 -> ".")
__FSBFB_Http("GET", "http://127.0.0.1:8080/mock/force_md5")
Local $h2 = _FSBFB_Open("127.0.0.1", "fritz1234", $sPw, False, 8080)
T("Second session", $h2 = 2)
T("Login MD5 fallback (older firmware)", StringLen(_FSBFB_Login()) = 16 And __FSBFB_Http("GET", "http://127.0.0.1:8080/mock/last_login") = "md5", _FSBFB_GetLastError())
_FSBFB_Select($h)
T("Switch session", _FSBFB_GetCurrent() = 1)
_FSBFB_Close($h2)

; Wrong password
Local $h3 = _FSBFB_Open("127.0.0.1", "fritz1234", "wrong", False, 8080)
_FSBFB_Login()
T("Wrong password -> login error", @error = $FSBFB_ERR_LOGIN)
_FSBFB_GetDeviceInfo()
T("Wrong password -> TR-064 login error", @error = $FSBFB_ERR_LOGIN, @error & "/" & @extended)
Local $aPP3 = _FSBFB_GetPhonePorts()
T("Wrong password -> phone list passes the error on", @error = $FSBFB_ERR_LOGIN And UBound($aPP3) = 0, @error & "/" & @extended)
_FSBFB_Close($h3)

; Not reachable
Local $h4 = _FSBFB_Open("127.0.0.1", "u", "p", False, 8099)
_FSBFB_SetOption("Timeout", 2000)
_FSBFB_Login()
T("Box not reachable -> HTTP error", @error = $FSBFB_ERR_HTTP)
_FSBFB_Close($h4)

FileWriteLine($g_hLog, "RESULT: " & $g_iPass & " passed, " & $g_iFail & " failed")
FileClose($g_hLog)
