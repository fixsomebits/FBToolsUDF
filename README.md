# FixSomeBits FBToolsUDF

AutoIt UDF for controlling a **FRITZ!Box** from scripts – successor of my earlier UDF *_FB_Tools* (2012–2015).
It automates tasks that otherwise can only be done by hand in the web interface: switching WLAN/guest access, answering machines, call barrings, call list, phonebooks, home network devices, Wake on LAN, parental control, routes, port forwardings, smart home devices, backing up the settings and much more.

- **New login method**: PBKDF2-HMAC-SHA256 according to the *Technical Note Session ID* (FRITZ!OS 7.24 or newer), automatic MD5 fallback for older firmware
- **TR-064** – the official, version-stable interface – fully usable, plus about 85 convenience functions
- **Smart home** via the AHA HTTP interface (complete) and the new Smart Home REST API (FRITZ!OS 8.20/8.50)
- **Several boxes** at the same time (e.g. for customer environments)
- **No further UDFs required** (the old WinHttp.au3 is no longer needed)
- **Compatibility layer**: existing scripts with `#include "_FB_Tools.au3"` keep running without changes

Requirements: AutoIt 3.3.16.1 or newer, Windows 7 or newer (PBKDF2 via `bcrypt.dll`).

## Files

| File | Content |
|---|---|
| `FBToolsUDF.au3` | the UDF (a single file) |
| `FBToolsUDF_Demo.au3` | test and demo GUI with function list, **TR-064 explorer** and raw requests to the web interface |
| `_FB_Tools.au3`, `_FB_Tools_api.au3`, `_FB_Tools_log.au3` | compatibility layer for old scripts |
| `FBTools.ini.example` | sample configuration |
| `examples/` | eleven ready-to-use example scripts, from guest WLAN timer to "Kein Bier vor 4" (see `examples/README.md`) |
| `tests/` | simulator and test scripts (see `tests/README.md`) |
| `LICENSE`, `NOTICE` | GPL-3.0-or-later with additional terms and permissions (see License) |

## Preparing the FRITZ!Box

1. Create a **dedicated user for scripts** (*System > FRITZ!Box Users*) with only the rights needed (e.g. "FRITZ!Box settings", "Voice messages, fax messages, FRITZ!App Fon and call list", "Smart Home").
2. **Allow TR-064**: *Home Network > Network > Network Settings > Home network sharing > "Allow access for applications"*.
3. For `_FSBFB_Dial`: enable *Telephony > Calls > Dialing aid*.
4. With **two-factor confirmation** enabled, some changes require a confirmation at the box (TR-064 error 866).

The menu names above are those of the English web interface; they may differ slightly depending on the FRITZ!OS version.

## Quick start

```autoit
#include "FBToolsUDF.au3"

_FSBFB_Open("fritz.box", "script", "secret")   ; empty user = most recently logged-in user
If @error Then Exit

; TR-064 (authenticates itself)
ConsoleWrite("Model: " & _FSBFB_GetValue(_FSBFB_GetDeviceInfo(), "NewModelName") & @CRLF)
ConsoleWrite("External IP: " & _FSBFB_GetExternalIP() & @CRLF)
_FSBFB_GuestWLAN_SetEnable(True)
_FSBFB_TAM_SetState(0, False)                    ; answering machine 0 off
_FSBFB_WakeOnLAN("00:11:22:33:44:55")

; Web interface / smart home (needs a SID; logs in automatically when required)
_FSBFB_Login()
If @error Then Exit MsgBox(16, "Login", _FSBFB_GetLastError())
_FSBFB_AHA_SetSwitch("11657 0240192", True)      ; switch on a FRITZ!DECT 200
ConsoleWrite(_FSBFB_ArrayToString(_FSBFB_AHA_GetDeviceList()))

_FSBFB_Close()                                   ; logs out and releases the session
```

Any TR-064 action (names according to the AVM docs or the TR-064 explorer of the demo):

```autoit
Local $aRes = _FSBFB_TR064_Call("WLANConfiguration3", "X_AVM-DE_GetWLANExtInfo")
ConsoleWrite(_FSBFB_GetValue($aRes, "NewX_AVM-DE_TimeRemain") & @CRLF)
_FSBFB_TR064_Call("X_AVM-DE_OnTel1", "SetDeflectionEnable", _FSBFB_Args("NewDeflectionId", 0, "NewEnable", 1))
```

Several boxes:

```autoit
Local $hA = _FSBFB_OpenFromIni(@ScriptDir & "\FBTools.ini", "Box")
Local $hB = _FSBFB_OpenFromIni(@ScriptDir & "\FBTools.ini", "Box2")
_FSBFB_Select($hA)
ConsoleWrite(_FSBFB_GetExternalIP() & @CRLF)
_FSBFB_Select($hB)
ConsoleWrite(_FSBFB_GetExternalIP() & @CRLF)
```

## Error handling

On failure every function sets `@error` (constants `$FSBFB_ERR_*`) and `@extended`; `_FSBFB_GetLastError()` returns the error as plain text, `_FSBFB_GetLastResponse()` the last raw response.

| @error | Meaning | @extended |
|---|---|---|
| `$FSBFB_ERR_HTTP` | no connection / HTTP error | HTTP status (0 = no connection) |
| `$FSBFB_ERR_LOGIN` | login failed | lock time in seconds, if any |
| `$FSBFB_ERR_TR064` | TR-064 error of the box | UPnP code: 401 unknown action, 402 invalid arguments, 606 not authorized, 713/714 invalid index/entry, 820 internal error, 866–868 two-factor |
| `$FSBFB_ERR_NOSERVICE` | service does not exist on this box | |
| `$FSBFB_ERR_FAILED` | rejected by the box / value unknown (e.g. AHA "inval") | |

Logging: `_FSBFB_SetLog($FSBFB_LOG_VERBOSE, True, "C:\Logs\fb.log")` – or pass your own function (`_FSBFB_SetLog(Default, Default, Default, "MyLog")`, signature `MyLog($sText, $iLevel)`), e.g. as a bridge to LogFile.au3. Passwords are never logged; at debug level SIDs and responses are logged.

## Interfaces and stability

| Interface | Functions | Stability |
|---|---|---|
| TR-064 (SOAP, port 49000/49443) | `_FSBFB_TR064_*` and most convenience functions | **officially documented**, version-stable – preferred |
| AHA HTTP interface | `_FSBFB_AHA_*` | official, frozen according to FRITZ!, remains available |
| Smart Home REST API | `_FSBFB_SHRest_*` | official from FRITZ!OS 8.20, successor of AHA |
| Web interface `data.lua`, `query.lua`, `/api/v0/generic`, `firmwarecfg` | `_FSBFB_Web_*`, `_FSBFB_VPN_*`, `_FSBFB_DataLua`, `_FSBFB_QueryLua`, `_FSBFB_ApiRequest` | **unofficial**, may change with every FRITZ!OS version |

Functions without an official counterpart (box name, parental control lists, network list cleanup, LED, CPU temperature, VPN, backup) use the web interface. What exactly the web interface sends is shown by the browser's developer tools (F12 > Network); with `_FSBFB_DataLua()` or the "Web interface (raw)" tab of the demo this can be reproduced directly.

## Function overview

- **Sessions**: `_FSBFB_Open`, `_FSBFB_OpenFromIni`, `_FSBFB_Close`, `_FSBFB_Select`, `_FSBFB_GetCurrent`, `_FSBFB_SetOption`, `_FSBFB_GetOption`, `_FSBFB_ClearCache`
- **Login**: `_FSBFB_Login`, `_FSBFB_LoginViaTR064`, `_FSBFB_Logout`, `_FSBFB_IsLoggedIn`, `_FSBFB_GetSID`, `_FSBFB_SetSID`, `_FSBFB_GetRights`, `_FSBFB_HasRight`, `_FSBFB_GetUserList`, `_FSBFB_CalcResponsePBKDF2`, `_FSBFB_CalcResponseMD5`
- **General**: `_FSBFB_Version`, `_FSBFB_GetLastError`, `_FSBFB_GetLastResponse`, `_FSBFB_GetLastHeaders`, `_FSBFB_SetLog`, `_FSBFB_Log`, `_FSBFB_GetValue`, `_FSBFB_ArrayToString`, `_FSBFB_Args`, `_FSBFB_UrlEncode`, `_FSBFB_UrlDecode`, `_FSBFB_BoxReady`, `_FSBFB_GetBoxInfoXML`, `_FSBFB_GetSystemStatus`
- **TR-064 core**: `_FSBFB_TR064_GetServices`, `_FSBFB_TR064_HasService`, `_FSBFB_TR064_Call`, `_FSBFB_TR064_GetActions`, `_FSBFB_TR064_GetUrl`, `_FSBFB_TR064_DownloadPath`, `_FSBFB_TR064_UseTLS`
- **System**: `_FSBFB_GetDeviceInfo`, `_FSBFB_GetFirmwareVersion`, `_FSBFB_GetDeviceLog`, `_FSBFB_Reboot`, `_FSBFB_WaitForBox`, `_FSBFB_GetTimeInfo`, `_FSBFB_SetNTPServers`, `_FSBFB_FirmwareGetInfo`, `_FSBFB_FirmwareUpdate`, `_FSBFB_GetCurrentUser`
- **Internet/WAN**: `_FSBFB_GetExternalIP`, `_FSBFB_GetWANStatus`, `_FSBFB_IsInternetConnected`, `_FSBFB_Reconnect`, `_FSBFB_GetLinkProperties`, `_FSBFB_GetTrafficInfo`, `_FSBFB_GetOnlineMonitor`, `_FSBFB_GetDSLInfo`, `_FSBFB_PortMapping_List/_Add/_Delete`, `_FSBFB_GetMyFritzInfo`, `_FSBFB_GetRemoteAccessInfo`, `_FSBFB_GetDDNSInfo`
- **Static routes**: `_FSBFB_Route_List`, `_FSBFB_Route_Add`, `_FSBFB_Route_Delete`, `_FSBFB_Route_SetEnable`
- **Home network**: `_FSBFB_Hosts_GetList`, `_FSBFB_Hosts_GetByMAC`, `_FSBFB_Hosts_GetByIP`, `_FSBFB_WakeOnLAN`, `_FSBFB_Hosts_SetName`, `_FSBFB_Hosts_GetMeshTopology`, `_FSBFB_Hosts_SetInternetAccess`, `_FSBFB_Hosts_GetInternetAccess`, `_FSBFB_GetLANInfo`
- **WLAN**: `_FSBFB_WLAN_GetCount`, `_FSBFB_WLAN_GetGuestIndex`, `_FSBFB_WLAN_GetInfo`, `_FSBFB_WLAN_GetEnable`, `_FSBFB_WLAN_SetEnable`, `_FSBFB_WLAN_SetAll`, `_FSBFB_WLAN_SetSSID`, `_FSBFB_WLAN_GetPassword`, `_FSBFB_WLAN_SetPassword`, `_FSBFB_WLAN_GetClients`, `_FSBFB_GuestWLAN_GetInfo`, `_FSBFB_GuestWLAN_SetEnable`, `_FSBFB_GuestWLAN_SetPassword`
- **Telephony**: `_FSBFB_Dial`, `_FSBFB_DialHangup`, `_FSBFB_DialGetPhone`, `_FSBFB_DialSetPhone`, `_FSBFB_GetPhonePorts`, `_FSBFB_GetNumbers`, `_FSBFB_GetVoIPAccounts`, `_FSBFB_CallList_Get`, `_FSBFB_CallList_GetArray`, `_FSBFB_Phonebook_List`, `_FSBFB_Phonebook_Download`, `_FSBFB_Phonebook_GetEntries`, `_FSBFB_Phonebook_AddEntry`, `_FSBFB_Phonebook_DeleteEntry`, `_FSBFB_CallBarring_GetList`, `_FSBFB_CallBarring_Add`, `_FSBFB_CallBarring_Delete`, `_FSBFB_CallBarring_DeleteNumber`, `_FSBFB_Deflection_List`, `_FSBFB_Deflection_SetEnable`, `_FSBFB_AlarmClock_List`, `_FSBFB_AlarmClock_SetEnable`, `_FSBFB_DECT_GetHandsets`
- **Answering machine**: `_FSBFB_TAM_GetList`, `_FSBFB_TAM_GetInfo`, `_FSBFB_TAM_GetState`, `_FSBFB_TAM_SetState`, `_FSBFB_TAM_GetMessages`, `_FSBFB_TAM_DownloadMessage`, `_FSBFB_TAM_MarkMessage`, `_FSBFB_TAM_DeleteMessage`
- **Smart home (TR-064)**: `_FSBFB_HomeAuto_GetDevices`, `_FSBFB_HomeAuto_GetDevice`, `_FSBFB_HomeAuto_SetSwitch`
- **Smart home (AHA)**: `_FSBFB_AHA_Command`, `_FSBFB_AHA_GetSwitchList`, `_FSBFB_AHA_SetSwitch`, `_FSBFB_AHA_ToggleSwitch`, `_FSBFB_AHA_GetSwitchState/Present/Power/Energy`, `_FSBFB_AHA_GetName`, `_FSBFB_AHA_SetName`, `_FSBFB_AHA_GetTemperature`, `_FSBFB_AHA_GetHkrSetTemperature/Comfort/Eco`, `_FSBFB_AHA_SetHkrTemperature`, `_FSBFB_AHA_SetHkrBoost`, `_FSBFB_AHA_SetHkrWindowOpen`, `_FSBFB_AHA_HkrToCelsius`, `_FSBFB_AHA_CelsiusToHkr`, `_FSBFB_AHA_SetSimpleOnOff`, `_FSBFB_AHA_SetLevel`, `_FSBFB_AHA_SetLevelPercentage`, `_FSBFB_AHA_SetColor`, `_FSBFB_AHA_SetUnmappedColor`, `_FSBFB_AHA_SetColorTemperature`, `_FSBFB_AHA_GetColorDefaults`, `_FSBFB_AHA_SetBlind`, `_FSBFB_AHA_GetDeviceListInfos`, `_FSBFB_AHA_GetDeviceInfos`, `_FSBFB_AHA_GetBasicDeviceStats`, `_FSBFB_AHA_GetDeviceList`, `_FSBFB_AHA_GetTemplateList`, `_FSBFB_AHA_ApplyTemplate`, `_FSBFB_AHA_GetTriggerList`, `_FSBFB_AHA_SetTriggerActive`
- **Smart home (REST)**: `_FSBFB_SHRest_Get/_Put/_Post`, `_FSBFB_SHRest_GetOverview/Devices/Units/Groups/Templates/Triggers/Unit`, `_FSBFB_SHRest_SetOnOff`, `_FSBFB_SHRest_SetLevel`, `_FSBFB_SHRest_SetTemperature`, `_FSBFB_SHRest_SetBlind`, `_FSBFB_SHRest_ApplyTemplate`
- **Web interface (unofficial)**: `_FSBFB_WebRequest`, `_FSBFB_DataLua`, `_FSBFB_QueryLua`, `_FSBFB_ApiRequest`, `_FSBFB_Web_GetBoxName`, `_FSBFB_Web_SetBoxName`, `_FSBFB_Web_FilterList_Get/_Set` (black-/whitelist), `_FSBFB_Web_SetDeviceInternetBlock`, `_FSBFB_Web_SetDeviceProfile`, `_FSBFB_Web_GetNetworkDevices`, `_FSBFB_Web_CleanupNetworkDevices`, `_FSBFB_Web_GetOverview`, `_FSBFB_Web_SetLED`, `_FSBFB_Web_GetCPUTemperature`, `_FSBFB_Web_ClearEventLog`, `_FSBFB_VPN_GetList`, `_FSBFB_VPN_SetActive`
- **firmwarecfg**: `_FSBFB_Web_ExportConfig`, `_FSBFB_Web_PhonebookUpload`, `_FSBFB_Web_TAMUploadAnnouncement`, `_FSBFB_Web_TAMSetDefaultAnnouncement`
- **Call monitor**: `_FSBFB_CallMonitor_Enable`, `_FSBFB_CallMonitor_Open`, `_FSBFB_CallMonitor_Read`, `_FSBFB_CallMonitor_Close`, `_FSBFB_SetDateTimeByDial`

Values that do not change at runtime (type of internet connection, guest WLAN number, click-to-dial phones, TR-064 action lists) are cached per session; `_FSBFB_ClearCache()` discards them if the box is reconfigured while the script is running.

Table results (lists) contain the column names in row 0; single queries return 2D arrays `[Name][Value]`, to be read with `_FSBFB_GetValue()`.

## Examples

The folder `examples/` contains eleven ready-to-use scripts – from a guest WLAN timer, caller popup, new device alert and nightly config backup to the tribute to the FRITZ!Box easter egg "Kein Bier vor 4". Descriptions, configuration and more screenshots: [`examples/README.md`](examples/README.md).

<p>
<img src="examples/screenshots/nobeer_before.png" alt="FBNoBeerBefore4" width="400">
<img src="examples/screenshots/statusreport.png" alt="FBStatusReport" width="400">
</p>

## Migrating from _FB_Tools

Old scripts: put the three `_FB_Tools*.au3` of this project together with `FBToolsUDF.au3` into the existing include folder (replacing the old files). The old `_FB_Tools.ini` is still read. `WinHttp.au3` is no longer needed.

| old | new | Note |
|---|---|---|
| `_FB_Init`, `_FB_LogIn`, `_FB_logout` | `_FSBFB_Open`/`_FSBFB_OpenFromIni`, `_FSBFB_Login`, `_FSBFB_Logout` | login now PBKDF2, user is determined automatically |
| `_FB_PostForm`, `_FB_GetRequest`, `_FB_Request` | `_FSBFB_WebRequest`, `_FSBFB_DataLua` | new: SID added automatically, values URL-encoded, auto relogin |
| `_FB_SetWLANbyDial` | `_FSBFB_WLAN_SetAll` | TR-064 instead of dial code |
| `_FB_Get/SetWLANsettings`, `_FB_Get/SetGuestWLANsettings` | `_FSBFB_WLAN_*`, `_FSBFB_GuestWLAN_*` | guest: active, SSID and key are taken over |
| `_FB_Reboot`, `_FB_ReconnectInternet` | `_FSBFB_Reboot`, `_FSBFB_Reconnect` | TR-064 |
| `_FB_Dial`, `_FB_SetDialPort`, `_FB_Dial_Hangup` | `_FSBFB_Dial`, `_FSBFB_DialSetPhone`, `_FSBFB_DialHangup` | phone now by name; old port numbers 1–3, 50, 60–65 are mapped |
| `_FB_GetFonecallslist` | `_FSBFB_CallList_Get` / `_FSBFB_CallList_GetArray` | |
| `_FB_GetMSNs` | `_FSBFB_GetNumbers` | column "active" is not available via TR-064 ("unknown") |
| `_FB_Get/Set/ToggleTAMState` | `_FSBFB_TAM_GetState`/`_SetState` | |
| `_FB_GetBlacklist`, `_FB_Blacklist`, `_FB_UnBlacklist` | `_FSBFB_CallBarring_*` | incoming via TR-064; outgoing barrings still via the old web interface procedure |
| `GetAllStaticRoutesIPV4` & co. | `_FSBFB_Route_*` | TR-064 Layer3Forwarding instead of HTML parsing |
| `_FB_GetVPNs`, `_FB_SwitchVPN` | `_FSBFB_VPN_GetList`, `_FSBFB_VPN_SetActive` | via `/api/v0/generic/vpn` (FRITZ!OS ≥ 7.5x) |
| `_FB_PhoneBookDownload`/`Upload` | `_FSBFB_Phonebook_Download`, `_FSBFB_Web_PhonebookUpload` | |
| `_FB_UploadTAMVoice`, `_FB_SetDefaultTAMVoice` | `_FSBFB_Web_TAMUploadAnnouncement`, `_FSBFB_Web_TAMSetDefaultAnnouncement` | |
| `_FB_Get/SetBoxname`, `_FB_*KidsBlacklist`, `_FB_CleanupNetworkDevices` | `_FSBFB_Web_*` | web interface (unofficial) |
| `_FB_GetDECTsettings`, `_FB_GetLANsettings`, `_FB_GetTAM`, `_FB_SetTAM` etc. | – | taken over unchanged ("Legacy"), only work as long as the old web interface pages exist |

`_FB_Logfile()` is provided by `_FB_Tools_log.au3`. If you additionally include a file of your own that already defines `_FB_Logfile()`, remove the `#include "_FB_Tools_log.au3"` from `_FB_Tools_api.au3`.

Note: values returned by the old functions keep their previous (partly German) format, e.g. the number types "Festnetz"/"Mobilfunk" of `_FB_GetMSNs`, so existing scripts do not need to be changed.

## Test and development status

Tested under Wine against a FRITZ!Box simulator that emulates login (PBKDF2/MD5), TR-064 with content level authentication, AHA, `data.lua`, REST API, `firmwarecfg` and call monitor (90 UDF tests, 38 compatibility tests), plus the calculation examples from the AVM documents (PBKDF2, MD5 with umlaut, TR-064 digest). **Not yet tested against a real box** are in particular: HTTP digest mode (`TR064Auth = 1`), HTTPS/TLS, the unofficial web interface functions and the legacy functions of the compatibility layer.

Note on the AVM documentation: the PBKDF2 response example in the *Dec 2020* edition of the Technical Note is wrong; the one in the 2021 edition (`5A1722$1798a167…`) is correct and is what the UDF is tested against.

## Sources

- FRITZ! interface documentation: https://fritz.com/schnittstellen (TR-064 services, AHA HTTP interface, Smart Home REST API, Technical Note Session ID)
- fritzconnection (Python): https://github.com/kbr/fritzconnection
- FritzBoxShell: https://github.com/jhubig/FritzBoxShell
- _FB_Tools (predecessor, AutoIt forum): https://www.autoitscript.com/forum/topic/138989-fb-tools-manage-your-fritzbox-from-autoit/

## License

GPL-3.0-or-later with additional terms under section 7 of the GPL:
attribution of the author (7(b)) and marking of modified versions (7(c)).
Additional permissions allow compiled programs to contain the AutoIt runtime
and let you use this UDF in your own programs under a license of your choice,
as long as the UDF files themselves stay under the GPL and the attribution is
shown (UDF exception).
See [`LICENSE`](LICENSE) and [`NOTICE`](NOTICE) for the exact wording.

## Disclaimer / Haftungsausschluss

**EN:** This software is provided free of charge as a private, non-commercial
project, **without any warranty**. Use it at your own risk and keep backups.
Liability is limited to intent and gross negligence as far as the law allows;
mandatory statutory liability remains unaffected. Sections 15 to 17 of the GNU GPL v3 apply in addition.

**DE:** Diese Software wird unentgeltlich als privates, nicht-kommerzielles
Projekt bereitgestellt, **ohne Gewähr** für Fehlerfreiheit, Eignung für einen
bestimmten Zweck oder ununterbrochenen Betrieb. Die Nutzung erfolgt auf eigenes
Risiko; legen Sie vor dem Einsatz Datensicherungen an. Der Autor haftet nur für
Vorsatz und grobe Fahrlässigkeit (§§ 521, 523, 524 BGB); zwingende gesetzliche
Haftung bleibt unberührt. Ergänzend gelten die Abschnitte 15 bis 17 der GNU GPL v3.

## Contact

fixsomebits is a private, non-commercial hobby project.
Website: [www.fixsomebits.net](https://www.fixsomebits.net) · E-Mail: [info@fixsomebits.net](mailto:info@fixsomebits.net)
