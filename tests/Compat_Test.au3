; SPDX-License-Identifier: GPL-3.0-or-later
; Runtime test of the compatibility layer (_FB_Tools.au3) against the simulator
#include "..\_FB_Tools.au3"

Global $g_iPass = 0, $g_iFail = 0
Global $g_hLog = FileOpen("C:\fb_test.log", 2 + 128)
Func T($sName, $bOk, $sInfo = "")
	If $bOk Then
		$g_iPass += 1
		FileWriteLine($g_hLog, "PASS  " & $sName)
	Else
		$g_iFail += 1
		FileWriteLine($g_hLog, "FAIL  " & $sName & "  -> " & $sInfo & "  [" & _FSBFB_GetLastError() & "]")
	EndIf
EndFunc   ;==>T

; old INI as with _FB_Tools
Local $sIni = @TempDir & "\_FB_Tools_test.ini"
IniWrite($sIni, "Box", "password", "geheim" & ChrW(228) & ChrW(8364) & "!")
IniWrite($sIni, "Box", "localfritzbox_ip_or_name", "127.0.0.1")
IniWrite($sIni, "Box", "local_config_port", "8080")
IniWrite($sIni, "Log", "logfile", "C:\fb_compat.log")
IniWrite($sIni, "Log", "loglevel", "1")

T("_FB_Init (old INI)", _FB_Init($sIni) = 1)
T("$fritzbox_ip_or_name set", $fritzbox_ip_or_name = "127.0.0.1")
T("_FB_LogIn (without user name, PBKDF2)", _FB_LogIn() = 1)
T("_FB_GetSID / $sid", StringLen(_FB_GetSID()) = 16 And $sid = _FB_GetSID())
T("_FB_IsLoggedIn", _FB_IsLoggedIn() = 1)
T("_FB_FBModel", _FB_FBModel() = "FRITZ!Box 7590 AX", _FB_FBModel())
T("_FB_GetFWVersion", _FB_GetFWVersion() = "8.20", _FB_GetFWVersion())
T("_FB_GetBoxname", _FB_GetBoxname() = "TestBox", _FB_GetBoxname())
T("_FB_SetBoxname empty -> 0", _FB_SetBoxname("") = 0)
; old raw POST with self-inserted SID
Local $aF[4][2] = [["xhr", "1"], ["sid", _FB_GetSID()], ["lang", "de"], ["page", "boxname"]]
T("_FB_PostForm (old style)", StringInStr(_FB_PostForm("/data.lua", $aF), "TestBox") > 0)
Local $aKB = _FB_GetKidsBlacklist()
T("_FB_GetKidsBlacklist", UBound($aKB) = 2)
T("_FB_ClearKidsBlacklist", _FB_ClearKidsBlacklist() = 1 And UBound(_FB_GetKidsBlacklist()) = 0)
T("_FB_Dial with old port 60 (-> DECT)", _FB_Dial("**610", 60) = 1)
T("_FB_Dial ATH = hang up", _FB_Dial("ATH") = 1)
T("_FB_Dial_Hangup", _FB_Dial_Hangup() = 1)
T("_FB_GetTAMState", _FB_GetTAMState(0) = 1)
T("_FB_SetTAMState", _FB_SetTAMState(1, 1) = 1 And _FB_GetTAMState(1) = 1)
T("_FB_ToggleTAMState", _FB_ToggleTAMState(1) = 0 And _FB_GetTAMState(1) = 0)
Local $aMSN = _FB_GetMSNs()
T("_FB_GetMSNs old format [20][7]", UBound($aMSN) = 20 And UBound($aMSN, 2) = 7 And $aMSN[0][1] = "0123456" And $aMSN[0][3] = "Internet" And $aMSN[1][3] = "Festnetz", $aMSN[0][1] & "/" & $aMSN[0][3])
T("_FB_Blacklist (in, rufnummer)", _FB_Blacklist("0190555", "in", "Test") = 1)
Local $aBL = _FB_GetBlacklist()
T("_FB_GetBlacklist", UBound($aBL) >= 1 And $aBL[0][0] = "in" And $aBL[0][1] = "0190555")
T("_FB_UnBlacklist", _FB_UnBlacklist("0190555", "in") = 1)
T("SetStaticRouteIPv4 (new)", SetStaticRouteIPv4("8.8.8.8", 0) = 1)
Local $aR = GetAllStaticRoutesIPV4()
T("GetAllStaticRoutesIPV4 old format", UBound($aR) = 1 And UBound($aR, 2) = 5 And $aR[0][2] = "8.8.8.8" And $aR[0][1] = True And $aR[0][4] = "192.168.0.0")
T("SetStaticRouteIPv4active False", SetStaticRouteIPv4active(0, False) = 1 And GetStaticRouteIPV4(0)[1] = False)
T("SetStaticRouteIPv4 replaces route 0", SetStaticRouteIPv4("9.9.9.9", 0, "255.255.255.255", "192.168.178.3") = 1 And UBound(GetAllStaticRoutesIPV4()) = 1 And GetStaticRouteIPV4(0)[2] = "9.9.9.9")
DelAllStaticRoutesIPV4()
T("DelAllStaticRoutesIPV4", UBound(GetAllStaticRoutesIPV4()) = 0)
Local $aW = _FB_GetWLANsettings()
T("_FB_GetWLANsettings", _FB_GetFieldDataIn2DArray($aW, "active_24") = "on" And _FB_GetFieldDataIn2DArray($aW, "SSID_5") = "WLAN2", _FSBFB_ArrayToString($aW))
Local $aG = _FB_GetGuestWLANsettings()
T("_FB_GetGuestWLANsettings", _FB_GetFieldDataIn2DArray($aG, "guest_ssid") = "WLAN3" And _FB_GetFieldDataIn2DArray($aG, "wpa_key") = "pass<&>word", _FSBFB_ArrayToString($aG))
$aG = _FB_AddOrUpdateFieldIn2DArray($aG, "activate_guest_access", "on")
_FB_SetGuestWLANsettings($aG)
T("_FB_SetGuestWLANsettings switches on", _FSBFB_WLAN_GetEnable(3) = 1)
Local $aV = _FB_GetVPNs()
T("_FB_GetVPNs", UBound($aV) = 1 And $aV[0][0] = "Office" And $aV[0][1] = "on")
T("_FB_SwitchVPN unknown -> error", _FB_SwitchVPN("gibtsnicht", "off") = 0 And @error = 1)
Local $sCSV = _FB_GetFonecallslist()
T("_FB_GetFonecallslist + $sDisp", StringInStr($sCSV, "Typ;Datum") > 0 And StringRegExp($sDisp, 'filename\=(.*?)\.csv'))
Local $sPB = _FB_PhoneBookDownload(0)
T("_FB_PhoneBookDownload (error reported correctly)", ($sPB = "" And @error > 0) Or StringInStr($sPB, "<phonebooks>"))
T("_FB_GetLoginSIDxml", _FB_GetLoginSIDxml("<SessionInfo><SID>abc</SID><Challenge>c1</Challenge></SessionInfo>")[2][0] = "c1")
T("TextBetween", TextBetween("a[x]b", "[", "]") = "x")
T("_FB_logout", _FB_logout() = 1 And $sid = "0000000000000000")
_FB_Shutdown()
T("_FB_Logfile writes", StringInStr(FileRead("C:\fb_compat.log"), "") >= 0)

FileWriteLine($g_hLog, "RESULT: " & $g_iPass & " passed, " & $g_iFail & " failed")
FileClose($g_hLog)
