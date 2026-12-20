#Region ;**** Directives created by AutoIt3Wrapper_GUI ****
#AutoIt3Wrapper_UseUpx=n
#AutoIt3Wrapper_Res_Description=FixSomeBits FBTools Demo - Test and demo tool for the FixSomeBits FBToolsUDF (FRITZ!Box control)
#AutoIt3Wrapper_Res_Fileversion=1.4.2.0
#AutoIt3Wrapper_Res_ProductVersion=1.4.2.0
#AutoIt3Wrapper_Res_ProductName=FixSomeBits FBToolsUDF
#AutoIt3Wrapper_Res_CompanyName=fixsomebits
#AutoIt3Wrapper_Res_LegalCopyright=(c) 2026 Markus Debus
#AutoIt3Wrapper_Res_Language=1033
#EndRegion ;**** Directives created by AutoIt3Wrapper_GUI ****
; Note on the version directives: always increase Res_ProductVersion together with Res_Fileversion.
; With #AutoIt3Wrapper_Res_Fileversion_AutoIncrement=y only the file version is increased automatically - the product version
; then falls behind and has to be updated by hand.

; SPDX-License-Identifier: GPL-3.0-or-later
; ===============================================================================================================================
; FBToolsUDF_Demo.au3 - test and demo tool for the FBToolsUDF
; (c) 2026 Markus Debus - successor of _FB_ToolsGUI.au3
;
; Tab "Functions":         try out the convenience functions of the UDF (parameter 1/2 depending on the function)
; Tab "TR-064 Explorer":   call any TR-064 action of the box - services and actions are read from the box
; Tab "Web interface":       send raw requests to data.lua / query.lua / api/v0 / homeautoswitch.lua
;
; Tip: which data.lua parameters the web interface sends is shown by the browser's developer tools (F12 > Network).
; ===============================================================================================================================

#include <GUIConstantsEx.au3>
#include <EditConstants.au3>
#include <ListBoxConstants.au3>
#include <ComboConstants.au3>
#include <WindowsConstants.au3>
#include <StaticConstants.au3>
#include "FBToolsUDF.au3"

Opt("MustDeclareVars", 1)

Global $g_sIni = @ScriptDir & "\FBTools.ini"
Global $g_hFB = 0

; Actions of the "Functions" tab: display name | hint for parameter 1 | hint for parameter 2
Global $g_aActions[][3] = [ _
		["System: Device info (TR-064)", "", ""], _
		["System: Box info without login (jason_boxinfo.xml)", "", ""], _
		["System: Firmware update available?", "", ""], _
		["System: Event log", "", ""], _
		["System: Time / NTP", "", ""], _
		["System: CPU temperature (unofficial)", "", ""], _
		["System: Read box name", "", ""], _
		["System: Set box name", "new name", ""], _
		["System: Back up settings (export)", "Export password", "Target file"], _
		["System: REBOOT", "", ""], _
		["Internet: External IP + status", "", ""], _
		["Internet: Connection data / throughput", "", ""], _
		["Internet: DSL values", "", ""], _
		["Internet: Reconnect", "", ""], _
		["Internet: Port forwardings", "", ""], _
		["Internet: Static routes", "", ""], _
		["Internet: VPN connections", "", ""], _
		["Home network: Devices (all)", "", ""], _
		["Home network: Devices (active only)", "", ""], _
		["Home network: Wake on LAN", "MAC address", ""], _
		["Home network: Block/allow internet (IP)", "IP address", "1 = allow, 0 = block"], _
		["Home network: Parental control blacklist", "", ""], _
		["WLAN: Overview of all radio networks", "", ""], _
		["WLAN: Radio network on/off", "Number (1, 2, 3 ...)", "1 = on, 0 = off"], _
		["WLAN: Guest access on/off", "1 = on, 0 = off", ""], _
		["WLAN: Connected devices", "Number (1, 2, 3 ...)", ""], _
		["Telephony: Phone numbers", "", ""], _
		["Telephony: Click-to-dial phones", "", ""], _
		["Telephony: Dial", "Phone number", "Phone (empty = default)"], _
		["Telephony: Hang up", "", ""], _
		["Telephony: Call list", "Days (0 = all)", "Max. entries (0 = all)"], _
		["Telephony: Phonebooks", "", ""], _
		["Telephony: Phonebook entries", "Phonebook ID", ""], _
		["Telephony: Call barrings", "", ""], _
		["Telephony: Block phone number", "Phone number", "Name"], _
		["Telephony: Remove call barring", "Phone number", ""], _
		["Telephony: Call deflections", "", ""], _
		["Telephony: DECT devices", "", ""], _
		["TAM: Answering machines", "", ""], _
		["TAM: on/off", "TAM number (0 ...)", "1 = on, 0 = off"], _
		["TAM: Messages", "TAM number (0 ...)", ""], _
		["Smart home: Device list (AHA)", "", ""], _
		["Smart home: Switch plug (AHA)", "AIN", "1 = on, 0 = off, t = toggle"], _
		["Smart home: Radiator set point (AHA)", "AIN", "°C (8-28) or ON/OFF"], _
		["Smart home: Templates and routines (AHA)", "", ""], _
		["Smart Home: Units (REST API, FRITZ!OS 8.20+)", "", ""]]

#Region GUI
Global $hGUI = GUICreate("FixSomeBits FBToolsUDF " & _FSBFB_Version() & " - Demo and test", 980, 640)
GUICtrlCreateLabel("Box:", 10, 14, 30, 20)
Global $idHost = GUICtrlCreateInput(IniRead($g_sIni, "Box", "host", "fritz.box"), 42, 10, 130, 22)
GUICtrlCreateLabel("User:", 182, 14, 50, 20)
Global $idUser = GUICtrlCreateInput(IniRead($g_sIni, "Box", "username", ""), 234, 10, 110, 22)
GUICtrlSetTip(-1, "Empty = most recently logged-in user of the box")
GUICtrlCreateLabel("Password:", 354, 14, 52, 20)
Global $idPass = GUICtrlCreateInput(IniRead($g_sIni, "Box", "password", ""), 408, 10, 120, 22, $ES_PASSWORD)
Global $idHTTPS = GUICtrlCreateCheckbox("HTTPS", 540, 10, 60, 22)
Global $idTLS64 = GUICtrlCreateCheckbox("TR-064 per TLS", 604, 10, 100, 22)
Global $idLogin = GUICtrlCreateButton("Log in", 712, 8, 90, 26)
Global $idLogout = GUICtrlCreateButton("Log out", 806, 8, 80, 26)
Global $idStatus = GUICtrlCreateLabel("Not logged in", 892, 14, 85, 20)

Global $idTab = GUICtrlCreateTab(10, 44, 960, 586)

; --- Tab Functions ---------------------------------------------------------------------------------------------------------
GUICtrlCreateTabItem("Functions")
Global $idList = GUICtrlCreateList("", 20, 74, 330, 470, BitOR($LBS_NOTIFY, $WS_VSCROLL, $WS_BORDER))
For $i = 0 To UBound($g_aActions) - 1
	GUICtrlSetData($idList, $g_aActions[$i][0])
Next
Global $idLbl1 = GUICtrlCreateLabel("Parameter 1", 20, 552, 330, 16)
Global $idP1 = GUICtrlCreateInput("", 20, 568, 160, 22)
Global $idLbl2 = GUICtrlCreateLabel("", 190, 552, 160, 16)
Global $idP2 = GUICtrlCreateInput("", 190, 568, 160, 22)
Global $idRun = GUICtrlCreateButton("Run", 20, 596, 330, 26)
Global $idOut = GUICtrlCreateEdit("", 360, 74, 600, 548, BitOR($ES_MULTILINE, $ES_READONLY, $WS_VSCROLL, $WS_HSCROLL, $ES_AUTOVSCROLL))
GUICtrlSetFont($idOut, 9, 400, 0, "Consolas")

; --- Tab TR-064 Explorer ---------------------------------------------------------------------------------------------------
GUICtrlCreateTabItem("TR-064-Explorer")
GUICtrlCreateLabel("Service:", 20, 80, 50, 20)
Global $idSvc = GUICtrlCreateCombo("", 70, 76, 260, 22, BitOR($CBS_DROPDOWNLIST, $WS_VSCROLL))
Global $idSvcLoad = GUICtrlCreateButton("Load services", 336, 75, 100, 24)
GUICtrlCreateLabel("Action:", 450, 80, 45, 20)
Global $idAct = GUICtrlCreateCombo("", 496, 76, 330, 22, BitOR($CBS_DROPDOWNLIST, $WS_VSCROLL))
Global $idCall = GUICtrlCreateButton("Call", 836, 75, 120, 24)
GUICtrlCreateLabel("Input arguments (one Name=Value per line):", 20, 108, 300, 18)
Global $idArgs = GUICtrlCreateEdit("", 20, 126, 400, 494, BitOR($ES_MULTILINE, $WS_VSCROLL, $ES_WANTRETURN))
GUICtrlSetFont($idArgs, 9, 400, 0, "Consolas")
Global $idOut2 = GUICtrlCreateEdit("", 430, 126, 530, 494, BitOR($ES_MULTILINE, $ES_READONLY, $WS_VSCROLL, $WS_HSCROLL))
GUICtrlSetFont($idOut2, 9, 400, 0, "Consolas")
Global $g_aActInfo[0][3]

; --- Tab Web interface ----------------------------------------------------------------------------------------------------
GUICtrlCreateTabItem("Web interface (raw)")
GUICtrlCreateLabel("Type:", 20, 80, 30, 20)
Global $idRawType = GUICtrlCreateCombo("", 50, 76, 210, 22, $CBS_DROPDOWNLIST)
GUICtrlSetData($idRawType, "data.lua (page + parameters)|query.lua|api/v0 GET|api/v0 PUT (JSON)|homeautoswitch.lua (AHA)", "data.lua (page + parameters)")
GUICtrlCreateLabel("page / path / switchcmd:", 270, 80, 130, 20)
Global $idRawPage = GUICtrlCreateInput("overview", 400, 76, 230, 22)
Global $idRawSend = GUICtrlCreateButton("Send", 640, 75, 100, 24)
Global $idRawSave = GUICtrlCreateCheckbox("Open response as file", 750, 76, 200, 22)
GUICtrlCreateLabel("Parameters (a=1&&b=2) or JSON body:", 20, 108, 400, 18)
Global $idRawParams = GUICtrlCreateInput("xhrId=first&noMenuRef=1", 20, 126, 940, 22)
Global $idOut3 = GUICtrlCreateEdit("", 20, 156, 940, 464, BitOR($ES_MULTILINE, $ES_READONLY, $WS_VSCROLL, $WS_HSCROLL))
GUICtrlSetFont($idOut3, 9, 400, 0, "Consolas")
GUICtrlCreateTabItem("")
#EndRegion GUI

GUISetState(@SW_SHOW, $hGUI)
_FSBFB_SetLog($FSBFB_LOG_INFO, True, @ScriptDir & "\FBToolsUDF_Demo.log")

While 1
	Switch GUIGetMsg()
		Case $GUI_EVENT_CLOSE
			ExitLoop
		Case $idLogin
			Demo_Connect(True)
		Case $idLogout
			If $g_hFB Then
				_FSBFB_Logout()
				GUICtrlSetData($idStatus, "Logged out")
			EndIf
		Case $idList
			Demo_UpdateParamLabels()
		Case $idRun
			Demo_RunAction()
		Case $idSvcLoad
			Demo_LoadServices()
		Case $idSvc
			Demo_LoadActions()
		Case $idAct
			Demo_PrepareArgs()
		Case $idCall
			Demo_CallAction()
		Case $idRawSend
			Demo_RawRequest()
	EndSwitch
WEnd
If $g_hFB Then _FSBFB_Close($g_hFB)
GUIDelete($hGUI)
Exit

; Create or update the session; $bLogin = True additionally logs in to the web interface
Func Demo_Connect($bLogin = False)
	If $g_hFB = 0 Then
		$g_hFB = _FSBFB_Open(GUICtrlRead($idHost), GUICtrlRead($idUser), GUICtrlRead($idPass), GUICtrlRead($idHTTPS) = $GUI_CHECKED)
	Else
		_FSBFB_SetOption("Host", GUICtrlRead($idHost))
		_FSBFB_SetOption("User", GUICtrlRead($idUser))
		_FSBFB_SetOption("Password", GUICtrlRead($idPass))
		_FSBFB_SetOption("HTTPS", GUICtrlRead($idHTTPS) = $GUI_CHECKED)
		_FSBFB_SetOption("WebPort", (GUICtrlRead($idHTTPS) = $GUI_CHECKED) ? 443 : 80)
	EndIf
	If GUICtrlRead($idTLS64) = $GUI_CHECKED Then
		_FSBFB_TR064_UseTLS(True)
	Else
		_FSBFB_TR064_UseTLS(False)
	EndIf
	If Not $bLogin Then Return 1
	GUICtrlSetData($idStatus, "Logging in ...")
	_FSBFB_Login()
	If @error Then
		GUICtrlSetData($idStatus, "Error")
		MsgBox(16, "Login", _FSBFB_GetLastError(), 0, $hGUI)
		Return 0
	EndIf
	GUICtrlSetData($idStatus, "Logged in")
	Local $sRights = ""
	Local $aR = _FSBFB_GetRights()
	For $i = 0 To UBound($aR) - 1
		$sRights &= $aR[$i][0] & "=" & $aR[$i][1] & "  "
	Next
	GUICtrlSetData($idOut, "Logged in, SID " & _FSBFB_GetSID() & @CRLF & "Rechte: " & $sRights & @CRLF)
	Return 1
EndFunc   ;==>Demo_Connect

Func Demo_UpdateParamLabels()
	Local $i = Demo_ActionIndex()
	If $i < 0 Then Return
	GUICtrlSetData($idLbl1, $g_aActions[$i][1] = "" ? "(no parameter)" : $g_aActions[$i][1])
	GUICtrlSetData($idLbl2, $g_aActions[$i][2])
EndFunc   ;==>Demo_UpdateParamLabels

Func Demo_ActionIndex()
	Local $sSel = GUICtrlRead($idList)
	For $i = 0 To UBound($g_aActions) - 1
		If $g_aActions[$i][0] = $sSel Then Return $i
	Next
	Return -1
EndFunc   ;==>Demo_ActionIndex

Func Demo_Out($vData, $sTitle = "")
	Local $sText = ($sTitle <> "" ? "=== " & $sTitle & " ===" & @CRLF : "")
	If IsArray($vData) Then
		$sText &= _FSBFB_ArrayToString($vData)
	Else
		$sText &= $vData & @CRLF
	EndIf
	GUICtrlSetData($idOut, $sText)
EndFunc   ;==>Demo_Out

Func Demo_RunAction()
	Local $i = Demo_ActionIndex()
	If $i < 0 Then Return MsgBox(48, "Note", "Please select a function on the left.", 0, $hGUI)
	If $g_hFB = 0 Then Demo_Connect()
	Local $p1 = GUICtrlRead($idP1), $p2 = GUICtrlRead($idP2), $v, $sName = $g_aActions[$i][0]
	GUICtrlSetData($idOut, "Please wait ..." & @CRLF)
	Switch $sName
		Case "System: Device info (TR-064)"
			$v = _FSBFB_GetDeviceInfo()
		Case "System: Box info without login (jason_boxinfo.xml)"
			$v = _FSBFB_GetBoxInfoXML()
		Case "System: Firmware update available?"
			$v = _FSBFB_FirmwareGetInfo()
		Case "System: Event log"
			$v = _FSBFB_GetDeviceLog()
		Case "System: Time / NTP"
			$v = _FSBFB_GetTimeInfo()
		Case "System: CPU temperature (unofficial)"
			$v = _FSBFB_Web_GetCPUTemperature()
		Case "System: Read box name"
			$v = _FSBFB_Web_GetBoxName()
		Case "System: Set box name"
			If MsgBox(36, "Boxname", "The name is also used for WLAN, MyFRITZ!, DECT etc. and cannot be cleared again. Continue?", 0, $hGUI) <> 6 Then Return
			$v = _FSBFB_Web_SetBoxName($p1)
		Case "System: Back up settings (export)"
			If $p2 = "" Then $p2 = @ScriptDir & "\FRITZ.Box_" & @YEAR & @MON & @MDAY & ".export"
			$v = _FSBFB_Web_ExportConfig($p1, $p2) ? "Saved: " & $p2 : "Error"
		Case "System: REBOOT"
			If MsgBox(36 + 256, "Restart", "Restart the FRITZ!Box now?", 0, $hGUI) <> 6 Then Return
			$v = _FSBFB_Reboot()
		Case "Internet: External IP + status"
			$v = "External IP: " & _FSBFB_GetExternalIP() & @CRLF & _FSBFB_ArrayToString(_FSBFB_GetWANStatus())
		Case "Internet: Connection data / throughput"
			$v = _FSBFB_ArrayToString(_FSBFB_GetLinkProperties()) & @CRLF & _FSBFB_ArrayToString(_FSBFB_GetTrafficInfo())
		Case "Internet: DSL values"
			$v = _FSBFB_GetDSLInfo()
		Case "Internet: Reconnect"
			If MsgBox(36 + 256, "Reconnect", "Disconnect and re-establish the internet connection now?", 0, $hGUI) <> 6 Then Return
			$v = _FSBFB_Reconnect()
		Case "Internet: Port forwardings"
			$v = _FSBFB_PortMapping_List()
		Case "Internet: Static routes"
			$v = _FSBFB_Route_List()
		Case "Internet: VPN connections"
			$v = _FSBFB_VPN_GetList()
		Case "Home network: Devices (all)"
			$v = _FSBFB_Hosts_GetList()
		Case "Home network: Devices (active only)"
			$v = _FSBFB_Hosts_GetList(True)
		Case "Home network: Wake on LAN"
			$v = _FSBFB_WakeOnLAN($p1)
		Case "Home network: Block/allow internet (IP)"
			$v = _FSBFB_Hosts_SetInternetAccess($p1, $p2 = "1")
		Case "Home network: Parental control blacklist"
			$v = _FSBFB_Web_FilterList_Get("black")
		Case "WLAN: Overview of all radio networks"
			$v = ""
			For $n = 1 To _FSBFB_WLAN_GetCount()
				Local $aW = _FSBFB_WLAN_GetInfo($n)
				$v &= "WLANConfiguration" & $n & ": " & _FSBFB_GetValue($aW, "NewSSID") & "  active=" & _FSBFB_GetValue($aW, "NewEnable") & _
						"  Type=" & _FSBFB_GetValue($aW, "NewX_AVM-DE_APType") & "  Band=" & _FSBFB_GetValue($aW, "NewX_AVM-DE_FrequencyBand") & _
						"  channel=" & _FSBFB_GetValue($aW, "NewChannel") & @CRLF
			Next
		Case "WLAN: Radio network on/off"
			$v = _FSBFB_WLAN_SetEnable(Int($p1), $p2 = "1")
		Case "WLAN: Guest access on/off"
			$v = _FSBFB_GuestWLAN_SetEnable($p1 = "1")
		Case "WLAN: Connected devices"
			$v = _FSBFB_WLAN_GetClients(Int($p1) > 0 ? Int($p1) : 1)
		Case "Telephony: Phone numbers"
			$v = _FSBFB_GetNumbers()
		Case "Telephony: Click-to-dial phones"
			$v = _FSBFB_GetPhonePorts()
		Case "Telephony: Dial"
			$v = _FSBFB_Dial($p1, $p2)
		Case "Telephony: Hang up"
			$v = _FSBFB_DialHangup()
		Case "Telephony: Call list"
			$v = _FSBFB_CallList_GetArray(Int($p1), Int($p2))
		Case "Telephony: Phonebooks"
			$v = _FSBFB_Phonebook_List()
		Case "Telephony: Phonebook entries"
			$v = _FSBFB_Phonebook_GetEntries(Int($p1))
		Case "Telephony: Call barrings"
			$v = _FSBFB_CallBarring_GetList()
		Case "Telephony: Block phone number"
			$v = _FSBFB_CallBarring_Add($p1, $p2)
		Case "Telephony: Remove call barring"
			$v = _FSBFB_CallBarring_DeleteNumber($p1)
		Case "Telephony: Call deflections"
			$v = _FSBFB_Deflection_List()
		Case "Telephony: DECT devices"
			$v = _FSBFB_DECT_GetHandsets()
		Case "TAM: Answering machines"
			$v = _FSBFB_TAM_GetList()
		Case "TAM: on/off"
			$v = _FSBFB_TAM_SetState(Int($p1), $p2 = "1")
		Case "TAM: Messages"
			$v = _FSBFB_TAM_GetMessages(Int($p1))
		Case "Smart home: Device list (AHA)"
			$v = _FSBFB_AHA_GetDeviceList()
		Case "Smart home: Switch plug (AHA)"
			$v = (StringLower($p2) = "t") ? _FSBFB_AHA_ToggleSwitch($p1) : _FSBFB_AHA_SetSwitch($p1, $p2 = "1")
		Case "Smart home: Radiator set point (AHA)"
			$v = _FSBFB_AHA_SetHkrTemperature($p1, $p2)
		Case "Smart home: Templates and routines (AHA)"
			$v = "Templates:" & @CRLF & _FSBFB_ArrayToString(_FSBFB_AHA_GetTemplateList()) & @CRLF & "Routines:" & @CRLF & _FSBFB_ArrayToString(_FSBFB_AHA_GetTriggerList())
		Case "Smart Home: Units (REST API, FRITZ!OS 8.20+)"
			$v = _FSBFB_SHRest_GetUnits()
	EndSwitch
	Local $iErr = @error, $iExt = @extended
	If $iErr Then
		Demo_Out("ERROR " & $iErr & " / " & $iExt & ": " & _FSBFB_GetLastError() & @CRLF & @CRLF & "Result:" & @CRLF & (IsArray($v) ? _FSBFB_ArrayToString($v) : $v), $sName)
	Else
		Demo_Out($v, $sName)
	EndIf
EndFunc   ;==>Demo_RunAction

Func Demo_LoadServices()
	If $g_hFB = 0 Then Demo_Connect()
	Local $aSvc = _FSBFB_TR064_GetServices(True)
	If @error Then Return GUICtrlSetData($idOut2, "Error: " & _FSBFB_GetLastError())
	Local $sList = ""
	For $i = 0 To UBound($aSvc) - 1
		$sList &= "|" & $aSvc[$i][0]
	Next
	GUICtrlSetData($idSvc, $sList, $aSvc[0][0])
	Demo_LoadActions()
EndFunc   ;==>Demo_LoadServices

Func Demo_LoadActions()
	$g_aActInfo = _FSBFB_TR064_GetActions(GUICtrlRead($idSvc))
	If @error Then Return GUICtrlSetData($idOut2, "Error: " & _FSBFB_GetLastError())
	Local $sList = ""
	For $i = 0 To UBound($g_aActInfo) - 1
		$sList &= "|" & $g_aActInfo[$i][0]
	Next
	GUICtrlSetData($idAct, $sList, UBound($g_aActInfo) ? $g_aActInfo[0][0] : "")
	Demo_PrepareArgs()
EndFunc   ;==>Demo_LoadActions

Func Demo_PrepareArgs()
	Local $sAct = GUICtrlRead($idAct), $sArgs = ""
	For $i = 0 To UBound($g_aActInfo) - 1
		If $g_aActInfo[$i][0] = $sAct Then
			If $g_aActInfo[$i][1] <> "" Then $sArgs = StringReplace($g_aActInfo[$i][1], ",", "=" & @CRLF) & "="
			GUICtrlSetData($idOut2, "Output arguments: " & StringReplace($g_aActInfo[$i][2], ",", ", "))
		EndIf
	Next
	GUICtrlSetData($idArgs, $sArgs)
EndFunc   ;==>Demo_PrepareArgs

Func Demo_CallAction()
	Local $aArgs[0][2]
	Local $aLines = StringSplit(StringStripCR(GUICtrlRead($idArgs)), @LF, 2)
	For $i = 0 To UBound($aLines) - 1
		Local $iPos = StringInStr($aLines[$i], "=")
		If $iPos < 2 Then ContinueLoop
		ReDim $aArgs[UBound($aArgs) + 1][2]
		$aArgs[UBound($aArgs) - 1][0] = StringStripWS(StringLeft($aLines[$i], $iPos - 1), 3)
		$aArgs[UBound($aArgs) - 1][1] = StringMid($aLines[$i], $iPos + 1)
	Next
	Local $aRes = _FSBFB_TR064_Call(GUICtrlRead($idSvc), GUICtrlRead($idAct), $aArgs)
	Local $iErr = @error, $iExt = @extended
	If $iErr Then
		GUICtrlSetData($idOut2, "ERROR " & $iErr & " / " & $iExt & ": " & _FSBFB_GetLastError() & @CRLF & @CRLF & "Raw response:" & @CRLF & _FSBFB_GetLastResponse())
	Else
		GUICtrlSetData($idOut2, UBound($aRes) = 0 ? "OK (no output arguments)" : _FSBFB_ArrayToString($aRes))
	EndIf
EndFunc   ;==>Demo_CallAction

Func Demo_RawRequest()
	If $g_hFB = 0 Then Demo_Connect()
	Local $sType = GUICtrlRead($idRawType), $sPage = GUICtrlRead($idRawPage), $sParams = GUICtrlRead($idRawParams), $s
	Switch $sType
		Case "data.lua (page + parameters)"
			$s = _FSBFB_DataLua($sPage, $sParams)
		Case "query.lua"
			$s = _FSBFB_QueryLua($sParams)
		Case "api/v0 GET"
			$s = _FSBFB_ApiRequest("GET", $sPage)
		Case "api/v0 PUT (JSON)"
			$s = _FSBFB_ApiRequest("PUT", $sPage, $sParams)
		Case "homeautoswitch.lua (AHA)"
			Local $sAIN = ""
			If StringRegExp($sParams, "(?i)^ain=") Then
				$sAIN = _FSBFB_UrlDecode(StringRegExpReplace($sParams, "(?i)^ain=([^&]*).*$", "$1"))
				$sParams = StringRegExpReplace($sParams, "(?i)^ain=[^&]*&?", "")
			EndIf
			$s = _FSBFB_AHA_Command($sPage, $sAIN, $sParams)
	EndSwitch
	Local $iErr = @error, $iExt = @extended
	GUICtrlSetData($idOut3, ($iErr ? "ERROR " & $iErr & " / " & $iExt & ": " & _FSBFB_GetLastError() & @CRLF & @CRLF : "HTTP " & $iExt & @CRLF & @CRLF) & _FSBFB_GetLastResponse())
	If GUICtrlRead($idRawSave) = $GUI_CHECKED Then
		Local $sFile = @TempDir & "\fsbfb_response." & (StringLeft(StringStripWS($s, 1), 1) = "<" ? "html" : "json")
		Local $hFile = FileOpen($sFile, 2 + 256)
		FileWrite($hFile, $s)
		FileClose($hFile)
		ShellExecute($sFile)
	EndIf
EndFunc   ;==>Demo_RawRequest
