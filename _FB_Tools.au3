#include-once
; SPDX-License-Identifier: GPL-3.0-or-later
; ===============================================================================================================================
; Title .........: _FB_Tools.au3 - compatibility layer for FBToolsUDF
; Description ...: Replaces the old _FB_Tools.au3 (v1.650). All previous function names are kept:
;                  - functions with an official counterpart now run via TR-064 or the new UDF (more stable, independent
;                    of the HTML of the web interface)
;                  - functions without a counterpart (section "Legacy") are taken over unchanged from the old UDF and
;                    only work as long as the respective web interface page is still structured as it used to be.
; Author(s) .....: Markus Debus
; Remarks .......: Legacy functions taken over unchanged from _FB_Tools 1.650
; Copyright .....: (c) 2012-2026 Markus Debus
; Usage .........: #include "_FB_Tools.au3" as before. FBToolsUDF.au3, _FB_Tools_api.au3 and _FB_Tools_log.au3
;                  must be in the same folder.
; ===============================================================================================================================

#include "_FB_Tools_api.au3"

#Region Compatibility: redirected functions

Func _FB_SetBoxname($boxname)
	__FBCompat_Select()
	If $boxname = "" Then
		_FB_Logfile('_FB_SetBoxname() called with empty boxname')
		Return 0
	EndIf
	Local $iRet = _FSBFB_Web_SetBoxName($boxname)
	Return ($iRet = 1) ? 1 : 0
EndFunc   ;==>_FB_SetBoxname

Func _FB_GetBoxname()
	__FBCompat_Select()
	Local $s = _FSBFB_Web_GetBoxName()
	If @error Then Return SetError(1, 0, "")
	Return $s
EndFunc   ;==>_FB_GetBoxname

Func _FB_ClearKidsBlacklist()
	__FBCompat_Select()
	_FSBFB_Web_FilterList_Set("", "black")
	If @error Then Return SetError(1, 0, 0)
	Return 1
EndFunc   ;==>_FB_ClearKidsBlacklist

Func _FB_SetKidsBlacklist($urllist)
	__FBCompat_Select()
	_FSBFB_Web_FilterList_Set($urllist, "black")
	If @error Then Return SetError(1, 0, 0)
	Return 1
EndFunc   ;==>_FB_SetKidsBlacklist

Func _FB_GetKidsBlacklist()
	__FBCompat_Select()
	Local $a = _FSBFB_Web_FilterList_Get("black")
	If @error Then Return SetError(1, 0, $a)
	Return $a
EndFunc   ;==>_FB_GetKidsBlacklist

; --- Static routes: now via TR-064 Layer3Forwarding ------------------------------------------------------------------
; Format as before: [n][5] = [number][active (True/False)][destination IP][mask][gateway]
Func GetAllStaticRoutesIPV4()
	__FBCompat_Select()
	Local $aEmpty[0][5]
	Local $aList = _FSBFB_Route_List()
	If @error Then Return SetError(1, 0, $aEmpty)
	Local $aOut[0][5]
	For $i = 1 To UBound($aList) - 1
		If $aList[$i][3] = "0.0.0.0" Or $aList[$i][3] = "" Then ContinueLoop ; do not count the default route
		ReDim $aOut[UBound($aOut) + 1][5]
		$aOut[UBound($aOut) - 1][0] = UBound($aOut) - 1
		$aOut[UBound($aOut) - 1][1] = ($aList[$i][0] = "1")
		$aOut[UBound($aOut) - 1][2] = $aList[$i][3]
		$aOut[UBound($aOut) - 1][3] = $aList[$i][4]
		$aOut[UBound($aOut) - 1][4] = $aList[$i][5]
	Next
	Return $aOut
EndFunc   ;==>GetAllStaticRoutesIPV4

Func GetStaticRouteIPV4($route = 0)
	Local $a_route[5]
	Local $a_all = GetAllStaticRoutesIPV4()
	If @error Then Return SetError(1, 0, $a_route)
	If $route > UBound($a_all) - 1 Or $route < 0 Then Return SetError(2, 0, $a_route)
	For $j = 0 To 4
		$a_route[$j] = $a_all[$route][$j]
	Next
	Return $a_route
EndFunc   ;==>GetStaticRouteIPV4

Func SetStaticRouteIPv4($ip, $routenumber, $mask = "255.255.255.255", $gateway = "192.168.0.0", $active = True)
	Local $aIP = StringSplit($ip, "."), $aMask = StringSplit($mask, "."), $aGw = StringSplit($gateway, ".")
	If $aIP[0] <> 4 Or $aMask[0] <> 4 Or $aGw[0] <> 4 Then Return SetError(1, 0, 0)
	Local $a_all = GetAllStaticRoutesIPV4()
	; an existing route with this number is replaced (like "Edit" in the web interface)
	If $routenumber >= 0 And $routenumber < UBound($a_all) Then _FSBFB_Route_Delete($a_all[$routenumber][2], $a_all[$routenumber][3])
	_FSBFB_Route_Add($ip, $mask, $gateway, 0, $active)
	If @error Then Return SetError(1, 0, 0)
	Return 1
EndFunc   ;==>SetStaticRouteIPv4

Func SetStaticRouteIPv4active($route, $active = True)
	Local $a_route = GetStaticRouteIPV4($route)
	If @error Then Return SetError(1, 0, 0)
	_FSBFB_Route_SetEnable($a_route[2], $a_route[3], $active)
	If @error Then Return SetError(1, 0, 0)
	Return 1
EndFunc   ;==>SetStaticRouteIPv4active

Func DelStaticRouteIPV4($route) ; Caution: afterwards the numbers of the following routes shift
	Local $a_route = GetStaticRouteIPV4($route)
	If @error Then Return SetError(1, 0, 0)
	_FSBFB_Route_Delete($a_route[2], $a_route[3])
	If @error Then Return SetError(1, 0, 0)
	Return 1
EndFunc   ;==>DelStaticRouteIPV4

Func DelAllStaticRoutesIPV4()
	Local $a_all = GetAllStaticRoutesIPV4()
	For $route = UBound($a_all) - 1 To 0 Step -1
		ConsoleWrite("Deleting Route# " & $route & @CRLF)
		_FSBFB_Route_Delete($a_all[$route][2], $a_all[$route][3])
	Next
EndFunc   ;==>DelAllStaticRoutesIPV4

Func _FB_CleanupNetworkDevices()
	__FBCompat_Select()
	Return _FSBFB_Web_CleanupNetworkDevices()
EndFunc   ;==>_FB_CleanupNetworkDevices

Func _FB_SetDateTime()
	__FBCompat_Select()
	Local $iRet = _FSBFB_SetDateTimeByDial()
	Return ($iRet = 1) ? 1 : 0
EndFunc   ;==>_FB_SetDateTime

; WLAN now via TR-064 (also works without telephony); falls back to the dial code
Func _FB_SetWLANbyDial($onoff = 0)
	__FBCompat_Select()
	If $onoff <> 0 And $onoff <> 1 Then
		_FB_Logfile('_FB_SetWLAN() called with wrong parameter: ' & $onoff)
		Return 0
	EndIf
	If _FSBFB_WLAN_SetAll($onoff = 1) Then Return 1
	Return _FB_Dial($onoff = 1 ? '#96*1*' : '#96*0*')
EndFunc   ;==>_FB_SetWLANbyDial

Func _FB_Reboot()
	__FBCompat_Select()
	Local $iRet = _FSBFB_Reboot()
	Return ($iRet = 1) ? 1 : 0
EndFunc   ;==>_FB_Reboot

Func _FB_ReconnectInternet()
	__FBCompat_Select()
	Local $iRet = _FSBFB_Reconnect()
	Return ($iRet = 1) ? 1 : 0
EndFunc   ;==>_FB_ReconnectInternet

; Map old click-to-dial port numbers to TR-064 phone names:
; 1..3 = FON1..FON3 (analog), 50 = "all"/ISDN, 60..65 = DECT handset 1..6. A text is used directly as name.
Func __FBCompat_PhoneName($dialport)
	If $dialport = "" Then Return ""
	If Not StringIsDigit(String($dialport)) Then Return $dialport
	Local $iPort = Int($dialport)
	Local $aPorts = _FSBFB_GetPhonePorts()
	Local $aDect[0]
	For $i = 0 To UBound($aPorts) - 1
		If StringLeft($aPorts[$i], 5) = "DECT:" Then
			ReDim $aDect[UBound($aDect) + 1]
			$aDect[UBound($aDect) - 1] = $aPorts[$i]
		EndIf
	Next
	For $i = 0 To UBound($aPorts) - 1
		If $iPort >= 1 And $iPort <= 4 And StringLeft($aPorts[$i], 4) = "FON" & $iPort Then Return $aPorts[$i]
		If $iPort = 50 And (StringInStr($aPorts[$i], "ISDN") Or StringInStr($aPorts[$i], "Alle")) Then Return $aPorts[$i]
	Next
	If $iPort >= 60 And $iPort - 60 < UBound($aDect) Then Return $aDect[$iPort - 60]
	_FB_Logfile("_FB_Dial: Port " & $dialport & " cannot be mapped, using the configured click-to-dial phone", 2)
	Return ""
EndFunc   ;==>__FBCompat_PhoneName

Func _FB_Dial($number = "**9", $dialport = "")
	__FBCompat_Select()
	If $number = "ATH" Or StringStripWS($number, 8) = "" Or $number = "#" Then Return _FB_Dial_Hangup()
	Local $iRet = _FSBFB_Dial($number, __FBCompat_PhoneName($dialport))
	If $iRet = 1 Then
		_FB_Logfile("Dialing of number " & $number & " successful", 3)
		Return 1
	EndIf
	_FB_Logfile("Dialing of number " & $number & " failed", 2)
	Return 0
EndFunc   ;==>_FB_Dial

Func _FB_SetDialPort($dialport = "50")
	__FBCompat_Select()
	Local $sName = __FBCompat_PhoneName($dialport)
	If $sName = "" Then Return 0
	Return _FSBFB_DialSetPhone($sName)
EndFunc   ;==>_FB_SetDialPort

Func _FB_Dial_Hangup()
	__FBCompat_Select()
	Local $iRet = _FSBFB_DialHangup()
	Return ($iRet = 1) ? 1 : 0
EndFunc   ;==>_FB_Dial_Hangup

; Returns the call list as CSV text as before; $sDisp contains a file name
Func _FB_GetFonecallslist()
	__FBCompat_Select()
	Local $s = _FSBFB_CallList_Get(0, 0, True)
	If @error Then Return SetError(1, 0, "")
	$sDisp = "attachment; filename=FRITZ!Box_Anrufliste_" & @YEAR & @MON & @MDAY & ".csv"
	Return $s
EndFunc   ;==>_FB_GetFonecallslist

; --- Guest WLAN / WLAN: fields as before, values now via TR-064 -----------------------------------------------------------
Func _FB_GetGuestWLANsettings()
	__FBCompat_Select()
	Local $a[0][2]
	Local $iG = _FSBFB_WLAN_GetGuestIndex()
	If $iG = 0 Then Return SetError(1, 0, $a)
	Local $aInfo = _FSBFB_WLAN_GetInfo($iG)
	If @error Then Return SetError(1, 0, $a)
	If _FSBFB_GetValue($aInfo, "NewEnable") = "1" Then $a = _FB_AddOrUpdateFieldIn2DArray($a, "activate_guest_access", "on")
	$a = _FB_AddOrUpdateFieldIn2DArray($a, "guest_ssid", _FSBFB_GetValue($aInfo, "NewSSID"))
	Local $sBeacon = _FSBFB_GetValue($aInfo, "NewBeaconType"), $sMode = "3"
	Switch $sBeacon
		Case "WPA"
			$sMode = "2"
		Case "WPAand11i"
			$sMode = "4"
		Case "None", "OWETrans"
			$sMode = "5"
	EndSwitch
	$a = _FB_AddOrUpdateFieldIn2DArray($a, "sec_mode", $sMode)
	$a = _FB_AddOrUpdateFieldIn2DArray($a, "wpa_key", _FSBFB_WLAN_GetPassword($iG))
	$a = _FB_AddOrUpdateFieldIn2DArray($a, "user_isolation", (_FSBFB_GetValue($aInfo, "NewX_AVM-DE_UserIsolation") = "1") ? "on" : "off")
	If _FSBFB_GetValue($aInfo, "NewX_AVM-DE_TimeoutActive") = "1" Then $a = _FB_AddOrUpdateFieldIn2DArray($a, "down_time_activ", "on")
	$a = _FB_AddOrUpdateFieldIn2DArray($a, "down_time_value", _FSBFB_GetValue($aInfo, "NewX_AVM-DE_Timeout"))
	$a = _FB_AddOrUpdateFieldIn2DArray($a, "disconnect_guest_access", (_FSBFB_GetValue($aInfo, "NewX_AVM-DE_NoForcedOff") = "1") ? "off" : "on")
	Return $a
EndFunc   ;==>_FB_GetGuestWLANsettings

; Takes over activate_guest_access, guest_ssid and wpa_key. Further fields are ignored (see README).
Func _FB_SetGuestWLANsettings($aGuestwlansettings)
	__FBCompat_Select()
	Local $iG = _FSBFB_WLAN_GetGuestIndex()
	If $iG = 0 Then Return SetError(1, 0, 0)
	Local $sSSID = _FB_GetFieldDataIn2DArray($aGuestwlansettings, "guest_ssid")
	If $sSSID <> "" Then _FSBFB_WLAN_SetSSID($iG, $sSSID)
	Local $sKey = _FB_GetFieldDataIn2DArray($aGuestwlansettings, "wpa_key")
	If $sKey <> "" And $sKey <> _FSBFB_WLAN_GetPassword($iG) Then _FSBFB_WLAN_SetPassword($iG, $sKey)
	_FSBFB_WLAN_SetEnable($iG, _FB_GetFieldDataIn2DArray($aGuestwlansettings, "activate_guest_access") = "on")
	If @error Then Return SetError(1, 0, 0)
	Return 1
EndFunc   ;==>_FB_SetGuestWLANsettings

Func _FB_GetWLANsettings()
	__FBCompat_Select()
	Local $a[0][2]
	Local $a24 = _FSBFB_TR064_Call("WLANConfiguration1", "GetInfo")
	If @error Then Return SetError(1, 0, $a)
	Local $a5 = _FSBFB_TR064_Call("WLANConfiguration2", "GetInfo")
	Local $bHas5 = (@error = 0) And (_FSBFB_WLAN_GetGuestIndex() <> 2)
	Local $b24 = (_FSBFB_GetValue($a24, "NewEnable") = "1"), $b5 = $bHas5 And (_FSBFB_GetValue($a5, "NewEnable") = "1")
	If $b24 Or $b5 Then $a = _FB_AddOrUpdateFieldIn2DArray($a, "active", "on")
	$a = _FB_AddOrUpdateFieldIn2DArray($a, "SSID", _FSBFB_GetValue($a24, "NewSSID"))
	If $b24 Then $a = _FB_AddOrUpdateFieldIn2DArray($a, "active_24", "on")
	$a = _FB_AddOrUpdateFieldIn2DArray($a, "SSID_24", _FSBFB_GetValue($a24, "NewSSID"))
	If $bHas5 Then
		If $b5 Then $a = _FB_AddOrUpdateFieldIn2DArray($a, "active_5", "on")
		$a = _FB_AddOrUpdateFieldIn2DArray($a, "SSID_5", _FSBFB_GetValue($a5, "NewSSID"))
	EndIf
	Local $sVisible = __FSBFB_TR064_Get("WLANConfiguration1", "GetBeaconAdvertisement", "NewBeaconAdvertisementEnabled")
	If $sVisible = "1" Then $a = _FB_AddOrUpdateFieldIn2DArray($a, "hidden_ssid", "on") ; "on" meant: name visible
	Return $a
EndFunc   ;==>_FB_GetWLANsettings

Func _FB_SetWLANsettings($wlansettings)
	__FBCompat_Select()
	Local $bHas5 = _FSBFB_TR064_HasService("WLANConfiguration2") And (_FSBFB_WLAN_GetGuestIndex() <> 2)
	Local $s24 = _FB_GetFieldDataIn2DArray($wlansettings, "SSID_24")
	If $s24 = "" Then $s24 = _FB_GetFieldDataIn2DArray($wlansettings, "SSID")
	If $s24 <> "" Then _FSBFB_WLAN_SetSSID(1, $s24)
	Local $sVisible = (_FB_GetFieldDataIn2DArray($wlansettings, "hidden_ssid") = "on") ? 1 : 0
	_FSBFB_TR064_Call("WLANConfiguration1", "SetBeaconAdvertisement", _FSBFB_Args("NewBeaconAdvertisementEnabled", $sVisible))
	_FSBFB_WLAN_SetEnable(1, _FB_GetFieldDataIn2DArray($wlansettings, "active_24") = "on")
	If $bHas5 Then
		Local $s5 = _FB_GetFieldDataIn2DArray($wlansettings, "SSID_5")
		If $s5 <> "" Then _FSBFB_WLAN_SetSSID(2, $s5)
		_FSBFB_TR064_Call("WLANConfiguration2", "SetBeaconAdvertisement", _FSBFB_Args("NewBeaconAdvertisementEnabled", $sVisible))
		_FSBFB_WLAN_SetEnable(2, _FB_GetFieldDataIn2DArray($wlansettings, "active_5") = "on")
	EndIf
	Return 1
EndFunc   ;==>_FB_SetWLANsettings

; --- VPN: now via /api/v0/generic/vpn ------------------------------------------------------------------------------------
; Format as before: [x][0] name, [1] on/off, [2] status 1/0, [3] internet IP, [4] src, [5] dst (4/5 stay empty)
Func _FB_GetVPNs()
	__FBCompat_Select()
	Local $vpn[0][6]
	Local $aList = _FSBFB_VPN_GetList()
	If @error Then Return $vpn
	ReDim $vpn[UBound($aList) - 1][6]
	For $i = 1 To UBound($aList) - 1
		$vpn[$i - 1][0] = $aList[$i][1]
		$vpn[$i - 1][1] = (__FSBFB_Bool($aList[$i][2]) ? "on" : "off")
		$vpn[$i - 1][2] = (__FSBFB_Bool($aList[$i][3]) ? "1" : "0")
		$vpn[$i - 1][3] = $aList[$i][4]
	Next
	Return $vpn
EndFunc   ;==>_FB_GetVPNs

Func _FB_SwitchVPN($vpnname, $onoff = "on")
	__FBCompat_Select()
	_FSBFB_VPN_SetActive($vpnname, ($onoff = "on"))
	If @error Then
		_FB_Logfile("VPN '" & $vpnname & "' not found or not switched: " & _FSBFB_GetLastError())
		Return SetError(1, 0, 0)
	EndIf
	Return 1
EndFunc   ;==>_FB_SwitchVPN

; --- Phone numbers: format as before [20][7] = active, number, name, type, provider, vanity, ID --------------------------------
Func _FB_GetMSNs()
	__FBCompat_Select()
	Local $MSNs[20][7]
	Local $aNum = _FSBFB_GetNumbers()
	If @error Or UBound($aNum) < 2 Then Return SetError(1, 0, $MSNs)
	For $i = 1 To UBound($aNum) - 1
		If $i > 20 Then ExitLoop
		$MSNs[$i - 1][0] = "unknown"
		$MSNs[$i - 1][1] = $aNum[$i][0]
		$MSNs[$i - 1][2] = $aNum[$i][3]
		Switch $aNum[$i][1]
			Case "eVoIP"
				$MSNs[$i - 1][3] = "Internet"
			Case "eGSM"
				$MSNs[$i - 1][3] = "Mobilfunk" ; old _FB_Tools format: German type names (Mobilfunk = mobile, Festnetz = landline)
			Case Else
				$MSNs[$i - 1][3] = "Festnetz"
		EndSwitch
		$MSNs[$i - 1][6] = StringLower(StringTrimLeft($aNum[$i][1], 1)) & ":" & $aNum[$i][2]
	Next
	Return $MSNs
EndFunc   ;==>_FB_GetMSNs

; --- Answering machine ------------------------------------------------------------------------------------------------------
Func _FB_SetTAMState($tam = 0, $state = 0)
	__FBCompat_Select()
	Local $iCur = _FSBFB_TAM_GetState($tam)
	If @error Then Return SetError(1, 0, 0)
	If $iCur = $state Then Return $iCur
	_FSBFB_TAM_SetState($tam, $state = 1)
	If @error Then Return SetError(1, 0, 0)
	Return _FSBFB_TAM_GetState($tam)
EndFunc   ;==>_FB_SetTAMState

Func _FB_ToggleTAMState($tam = 0)
	__FBCompat_Select()
	Local $iCur = _FSBFB_TAM_GetState($tam)
	If @error Then Return SetError(1, 0, -1)
	_FSBFB_TAM_SetState($tam, $iCur = 0)
	If @error Then Return SetError(1, 0, -1)
	Return ($iCur = 0) ? 1 : 0
EndFunc   ;==>_FB_ToggleTAMState

Func _FB_GetTAMState($tam = 0)
	__FBCompat_Select()
	Local $i = _FSBFB_TAM_GetState($tam)
	If @error Then Return SetError(1, 0, 0)
	Return $i
EndFunc   ;==>_FB_GetTAMState

; --- Call barrings: incoming via TR-064, outgoing as before via the web interface -----------------------------------------
Func _FB_GetBlacklist()
	__FBCompat_Select()
	Local $aBlacklist[0][3]
	Local $aList = _FSBFB_CallBarring_GetList()
	If @error Then Return SetError(1, 0, $aBlacklist)
	For $i = 1 To UBound($aList) - 1
		If $aList[$i][2] = "" Then ContinueLoop
		ReDim $aBlacklist[UBound($aBlacklist) + 1][3]
		$aBlacklist[UBound($aBlacklist) - 1][0] = "in"
		$aBlacklist[UBound($aBlacklist) - 1][1] = $aList[$i][2]
		$aBlacklist[UBound($aBlacklist) - 1][2] = $aList[$i][1]
	Next
	; outgoing barrings are not available via TR-064 -> append the old evaluation
	Local $aOld = __FBLegacy_GetBlacklist()
	If Not @error Then
		For $i = 0 To UBound($aOld) - 1
			If $aOld[$i][0] <> "out" Then ContinueLoop
			ReDim $aBlacklist[UBound($aBlacklist) + 1][3]
			$aBlacklist[UBound($aBlacklist) - 1][0] = "out"
			$aBlacklist[UBound($aBlacklist) - 1][1] = $aOld[$i][1]
			$aBlacklist[UBound($aBlacklist) - 1][2] = $aOld[$i][2]
		Next
	EndIf
	Return $aBlacklist
EndFunc   ;==>_FB_GetBlacklist

Func _FB_UnBlacklist($sNumber, $sMode = "in")
	__FBCompat_Select()
	If $sNumber = "" Or ($sMode <> "in" And $sMode <> "out") Then Return SetError(2, 0, 0)
	If $sMode = "in" Then
		_FSBFB_CallBarring_DeleteNumber($sNumber)
		If @error Then Return SetError(1, 0, 0)
		Return 1
	EndIf
	Local $iRet = __FBLegacy_UnBlacklist($sNumber, $sMode)
	Return SetError(@error, 0, $iRet)
EndFunc   ;==>_FB_UnBlacklist

Func _FB_Blacklist($sNumber, $sMode = "in", $sName = "", $sKind = 'rufnummer')
	__FBCompat_Select()
	If $sMode = "in" And $sKind = "rufnummer" Then
		If $sNumber = "" Then Return SetError(1, 0, 0)
		_FSBFB_CallBarring_Add($sNumber, $sName)
		If @error Then Return SetError(1, 0, 0)
		Return 1
	EndIf
	Local $iRet = __FBLegacy_Blacklist($sNumber, $sMode, $sName, $sKind)
	Return SetError(@error, 0, $iRet)
EndFunc   ;==>_FB_Blacklist

; --- Announcements / phonebook ----------------------------------------------------------------------------------------------
Func _FB_SetDefaultTAMVoice($iTAMnumber = 0, $sWhich = "begin")
	__FBCompat_Select()
	If ($sWhich <> "begin" And $sWhich <> "end") Or Not IsInt($iTAMnumber) Then Return SetError(3, 0, 0)
	_FSBFB_Web_TAMSetDefaultAnnouncement($iTAMnumber, $sWhich)
	If @error Then Return SetError($sWhich = "begin" ? 1 : 2, 0, 0)
	Return 1
EndFunc   ;==>_FB_SetDefaultTAMVoice

Func _FB_UploadTAMVoice($sFileToUpload, $iTAMIndex = 0, $iTAMAnnounceType = 0)
	__FBCompat_Select()
	If Not FileExists($sFileToUpload) Or Not _FB_FileHasAudioExtensions($sFileToUpload) Or $iTAMIndex < 0 Or $iTAMIndex > 4 Or _
			($iTAMAnnounceType <> 0 And $iTAMAnnounceType <> 1) Then Return SetError(4, 0, 0)
	_FSBFB_Web_TAMUploadAnnouncement($sFileToUpload, $iTAMIndex, $iTAMAnnounceType)
	If @error = $FSBFB_ERR_FAILED Then Return SetError(2, 0, 0)
	If @error Then Return SetError(3, 0, 0)
	Return 1
EndFunc   ;==>_FB_UploadTAMVoice

Func _FB_PhoneBookDownload($iPBid, $sPBexportname = "")
	__FBCompat_Select()
	If Not IsInt($iPBid) Then Return SetError(3, 0, "")
	If $sPBexportname = "" Then $sPBexportname = "phonebook" & $iPBid
	Local $s = _FSBFB_Phonebook_Download($iPBid)
	If @error = $FSBFB_ERR_PARSE Then Return SetError(2, 0, "")
	If @error Then Return SetError(1, 0, "")
	$sDisp = 'attachment; filename="' & $sPBexportname & '.xml"'
	Return $s
EndFunc   ;==>_FB_PhoneBookDownload

Func _FB_PhoneBookUpload($iPBid, $sPBimportfile)
	__FBCompat_Select()
	If Not FileExists($sPBimportfile) Or Not IsInt($iPBid) Then Return SetError(4, 0, 0)
	_FSBFB_Web_PhonebookUpload($iPBid, $sPBimportfile)
	If @error = $FSBFB_ERR_FAILED Then Return SetError(2, 0, 0)
	If @error Then Return SetError(1, 0, 0)
	Return 1
EndFunc   ;==>_FB_PhoneBookUpload

#EndRegion Compatibility: redirected functions

#Region Legacy (unchanged from _FB_Tools v1.650, web interface HTML, only variable declarations added)
; Legacy function from _FB_Tools 1.650
Func _FB_GetDECTsettings()
	Local $error, $page, $result, $matches
	;read all dect settings and return them in an array
	$error = 0

	Local $dectcfg[0][2]

	$page = '/dect/dect_settings.lua'
	Local $fields[1][2] = [['sid', _FB_GetSID()]]
	$result = _FB_GetRequest($page, $fields)

	;dect on/off
	If StringInStr($result, '<input type="checkbox" id="uiViewActivateDect" name="dect_activ" onclick="onDectActiv()" >') Then
		;$dectcfg = _FB_AddOrUpdateFieldIn2DArray($dectcfg, "dect_activ", "off")
	ElseIf StringInStr($result, '<input type="checkbox" id="uiViewActivateDect" name="dect_activ" onclick="onDectActiv()" checked>') Then
		$dectcfg = _FB_AddOrUpdateFieldIn2DArray($dectcfg, "dect_activ", "on")
	Else
		$error = 1
	EndIf

	;dect pin (always "****") which means do not change
	;<input type="text" maxlength="4" size="4" id="uiViewDectPin" name="dect_pin" value="****" >

	If StringInStr($result, '<input type="text" maxlength="4" size="4" id="uiViewDectPin" name="dect_pin" value="****" >') Then
		$dectcfg = _FB_AddOrUpdateFieldIn2DArray($dectcfg, "dect_pin", "****")
	Else
		$error = 1
	EndIf

	;dect_power
	If StringInStr($result, '<input type="checkbox" id="uiViewDectPower" name="dect_power" onclick="onDectPower();" >') Then
		;$dectcfg = _FB_AddOrUpdateFieldIn2DArray($dectcfg, "dect_power", "off")
	ElseIf StringInStr($result, '<input type="checkbox" id="uiViewDectPower" name="dect_power" onclick="onDectPower();" checked>') Then
		$dectcfg = _FB_AddOrUpdateFieldIn2DArray($dectcfg, "dect_power", "on")
	Else
		$error = 1
	EndIf

	;dect_eco
	If StringInStr($result, '<input type="checkbox" id="uiViewDectEco" name="dect_eco" onclick="onEco();" >') Then
		;$dectcfg = _FB_AddOrUpdateFieldIn2DArray($dectcfg, "dect_eco", "off")
	ElseIf StringInStr($result, '<input type="checkbox" id="uiViewDectEco" name="dect_eco" onclick="onEco();" checked>') Then
		$dectcfg = _FB_AddOrUpdateFieldIn2DArray($dectcfg, "dect_eco", "on")
	Else
		$error = 1
	EndIf

	;dect_eco_modi
	;<input type="radio" name="dect_eco_modi" value="1" id="uiViewDectEcoModiAlways" >
	;<input type="radio" name="dect_eco_modi" value="2" id="uiViewDectEcoModiSelect" checked>

	If StringInStr($result, '<input type="radio" name="dect_eco_modi" value="1" id="uiViewDectEcoModiAlways" checked>') Then
		$dectcfg = _FB_AddOrUpdateFieldIn2DArray($dectcfg, "dect_eco_modi", "1")
	ElseIf StringInStr($result, '<input type="radio" name="dect_eco_modi" value="2" id="uiViewDectEcoModiSelect" checked>') Then
		$dectcfg = _FB_AddOrUpdateFieldIn2DArray($dectcfg, "dect_eco_modi", "2")
	Else
		$error = 1
	EndIf

	;<input type="text" name="starthh" id="uiStartHH" size="3" maxlength="2" value="00"/>
	$matches = StringRegExp($result, 'name="starthh" id="uiStartHH" size="3" maxlength="2" value="([^"]*)"/>', 3)
	If Not @error And $matches[0] <> "" Then
		$dectcfg = _FB_AddOrUpdateFieldIn2DArray($dectcfg, 'starthh', $matches[0])
	Else
		;$dectcfg = _FB_AddOrUpdateFieldIn2DArray($dectcfg, 'starthh', "00")
		$error = 1
	EndIf


	;<input type="text" name="startmm" id="uiStartMM" size="3" maxlength="2" value="00"/>
	$matches = StringRegExp($result, 'name="startmm" id="uiStartMM" size="3" maxlength="2" value="([^"]*)"/>', 3)
	If Not @error And $matches[0] <> "" Then
		$dectcfg = _FB_AddOrUpdateFieldIn2DArray($dectcfg, 'startmm', $matches[0])
	Else
		;$dectcfg = _FB_AddOrUpdateFieldIn2DArray($dectcfg, 'startmm', "00")
		$error = 1
	EndIf
	;<input type="text" name="endhh" id="uiEndHH" size="3" maxlength="2" value="00"/>
	$matches = StringRegExp($result, 'name="endhh" id="uiEndHH" size="3" maxlength="2" value="([^"]*)"/>', 3)
	If Not @error And $matches[0] <> "" Then
		$dectcfg = _FB_AddOrUpdateFieldIn2DArray($dectcfg, 'endhh', $matches[0])
	Else
		;$dectcfg = _FB_AddOrUpdateFieldIn2DArray($dectcfg, 'endhh', "00")
		$error = 1
	EndIf

	;<input type="text" name="endmm" id="uiEndMM" size="3" maxlength="2" value="00"/>
	$matches = StringRegExp($result, 'name="endmm" id="uiEndMM" size="3" maxlength="2" value="([^"]*)"/>', 3)
	If Not @error And $matches[0] <> "" Then
		$dectcfg = _FB_AddOrUpdateFieldIn2DArray($dectcfg, 'endmm', $matches[0])
	Else
		;$dectcfg = _FB_AddOrUpdateFieldIn2DArray($dectcfg, 'endmm', "00")
		$error = 1
	EndIf

	;security
	;<input type="radio" name="dect_security" value="0" id="uiViewDectSecure" onclick="repeaterModeClick( this );" checked>
	;<input type="radio" name="dect_security" value="1" id="uiViewDectOpen" onclick="repeaterModeClick( this );" checked>
	If StringInStr($result, '<input type="radio" name="dect_security" value="0" id="uiViewDectSecure" onclick="repeaterModeClick( this );" checked>') Then
		$dectcfg = _FB_AddOrUpdateFieldIn2DArray($dectcfg, "dect_security", "0")
	ElseIf StringInStr($result, '<input type="radio" name="dect_security" value="1" id="uiViewDectOpen" onclick="repeaterModeClick( this );" checked>') Then
		$dectcfg = _FB_AddOrUpdateFieldIn2DArray($dectcfg, "dect_security", "1")
	Else
		$error = 1
	EndIf

	;<input type="checkbox" name="ext_security" id="uiExtSecurity" checked>
	If StringInStr($result, '<input type="checkbox" name="ext_security" id="uiExtSecurity" >') Then
		;$dectcfg = _FB_AddOrUpdateFieldIn2DArray($dectcfg, "ext_security", "off")
	ElseIf StringInStr($result, '<input type="checkbox" name="ext_security" id="uiExtSecurity" checked>') Then
		$dectcfg = _FB_AddOrUpdateFieldIn2DArray($dectcfg, "ext_security", "on")
	Else
		$error = 1
	EndIf

	;dectproblems
	If StringInStr($result, '<input type="checkbox" id="uiViewDectProblems" name="dect_problems" >') Then
		;$dectcfg = _FB_AddOrUpdateFieldIn2DArray($dectcfg, "dect_problems", "off")
	ElseIf StringInStr($result, '<input type="checkbox" id="uiViewDectProblems" name="dect_problems" checked>') Then
		$dectcfg = _FB_AddOrUpdateFieldIn2DArray($dectcfg, "dect_problems", "on")
	Else
		$error = 1
	EndIf

	If $error <> 0 Then SetError(1)
	Return $dectcfg
EndFunc   ;==>_FB_GetDECTsettings

; Legacy function from _FB_Tools 1.650
Func _FB_SetDECTsettings($dectsettings)
	Local $sResult
	;off
	;browser: xhr=1&sid=74bebd0d7fc447ca&lang=de&no_sidrenew=&dect_assi=0&btnSave=&oldpage=%2Fdect%2Fdect_settings.lua

	;on
	;browser: xhr=1&sid=74bebd0d7fc447ca&lang=de&no_sidrenew=&dect_activ=on&dect_pin=****&dect_power=on&dect_eco=on&dect_eco_modi=1&starthh=00&startmm=00&endhh=00&endmm=00&dect_security=0&ext_security=on&dect_problems=on&dect_assi=0&btnSave=&oldpage=%2Fdect%2Fdect_settings.lua

	Local $aTempdectsettings[0][2]
	;POST /data.lua xhr=1&sid=75304fb744c4153b&lang=de&no_sidrenew=&dect_activ=on&dect_pin=****&dect_power=on&dect_eco=on&dect_eco_modi=2&starthh=00&startmm=00&endhh=00&endmm=00&dect_security=0&ext_security=on&dect_assi=0&btnSave=&oldpage=%2Fdect%2Fdect_settings.lua
	;xhr=1&sid=75304fb744c4153b&lang=de&no_sidrenew=
	$aTempdectsettings = _FB_AddOrUpdateFieldIn2DArray($aTempdectsettings, 'xhr', "1")
	$aTempdectsettings = _FB_AddOrUpdateFieldIn2DArray($aTempdectsettings, 'sid', _FB_GetSID())
	$aTempdectsettings = _FB_AddOrUpdateFieldIn2DArray($aTempdectsettings, 'lang', "de")
	$aTempdectsettings = _FB_AddOrUpdateFieldIn2DArray($aTempdectsettings, 'no_sidrenew', "")

	_ArrayConcatenate($aTempdectsettings, $dectsettings)

	;dect_assi=0&btnSave=&oldpage=%2Fdect%2Fdect_settings.lua
	$aTempdectsettings = _FB_AddOrUpdateFieldIn2DArray($aTempdectsettings, 'dect_assi', "0")
	$aTempdectsettings = _FB_AddOrUpdateFieldIn2DArray($aTempdectsettings, 'btnSave', '')
	$aTempdectsettings = _FB_AddOrUpdateFieldIn2DArray($aTempdectsettings, 'oldpage', '%2Fdect%2Fdect_settings.lua')
	;_ArrayDisplay($aTempdectsettings)
	$sResult = _FB_PostForm('/data.lua', $aTempdectsettings)

EndFunc   ;==>_FB_SetDECTsettings

; Legacy function from _FB_Tools 1.650
Func _FB_GetLANsettings()
	Local $error, $result, $matches, $res, $res2
	$error = 0
	;Dim $lansettings[11][2] = [["guest_enabled", ""], ["eth0", ""], ["eth1", ""], ["eth2", ""], ["eth3", ""], ["set_tr_064", ""], ["upnp_activ", ""], ["use_broadcast", ""], ["time_server", ""], ["time_server_activ", ""], ["dns_rebind_list", ""]]

	Local $lansettings[0][2]
	;POST /data.lua xhr=1&sid=411b0c0cd575429a&lang=de&no_sidrenew=&guest_enabled=on&eth0=2&eth1=2&eth2=2&eth3=2&set_tr_064=on&upnp_activ=on&time_server=0.europe.pool.ntp.org&time_server_activ=on&dnsv6_server_activ=on&ipv6_pref=0&dns_rebind_list=&btnSave=&oldpage=%2Fnet%2Fnetwork_settings.lua
	;get current settings
	Local $fields[1][2] = [['sid', _FB_GetSID()]]
	$result = _FB_GetRequest('/net/network_settings.lua', $fields)

	;<input type="checkbox" id="uiViewGuest" name="guest_enabled" onclick="jxl.disableNode('uiViewGuestsUntrustedDiv', !this.checked)"checked>
	;<input type="checkbox" id="uiViewGuest" name="guest_enabled" onclick="jxl.disableNode('uiViewGuestsUntrustedDiv', !this.checked)">
	If StringInStr($result, '<input type="checkbox" id="uiViewGuest" name="guest_enabled" onclick="jxl.disableNode(''uiViewGuestsUntrustedDiv'', !this.checked)"checked>') Then
		$lansettings = _FB_AddOrUpdateFieldIn2DArray($lansettings, 'guest_enabled', 'on')
	ElseIf StringInStr($result, '<input type="checkbox" id="uiViewGuest" name="guest_enabled" onclick="jxl.disableNode(''uiViewGuestsUntrustedDiv'', !this.checked)">') Then
		;$lansettings = _FB_AddOrUpdateFieldIn2DArray($lansettings, 'guest_enabled', 'off')
	Else
		_FB_Logfile("Error: guest_enabled status could not be found")
		$error = 1
	EndIf

	;<input type="checkbox" id="uiViewGuestsUntrusted" name="guests_untrusted">
	;<input type="checkbox" id="uiViewGuestsUntrusted" name="guests_untrusted"checked>
	If StringInStr($result, '<input type="checkbox" id="uiViewGuestsUntrusted" name="guests_untrusted"checked>') Then
		$lansettings = _FB_AddOrUpdateFieldIn2DArray($lansettings, 'guests_untrusted', 'on')
	ElseIf StringInStr($result, '<input type="checkbox" id="uiViewGuestsUntrusted" name="guests_untrusted">') Then
		;$lansettings = _FB_AddOrUpdateFieldIn2DArray($lansettings, 'guests_untrusted', 'off')
	Else
		_FB_Logfile("Error: guests_untrusted status could not be found")
		$error = 1
	EndIf


	;eth0=1&eth1=1&eth2=1&eth3=1&time_server=0.europe.pool.ntp.org&time_server_activ=on&other_prefix_allowed=on&dnsv6_server_activ=on&ipv6_pref=0&dns_rebind_list=&btnSave=
	;eth0=2&eth1=2&eth2=2&eth3=2&time_server=0.europe.pool.ntp.org&time_server_activ=on&other_prefix_allowed=on&dnsv6_server_activ=on&ipv6_pref=0&dns_rebind_list=&btnSave=
	;guest_enabled=on&eth0=2&eth1=2&eth2=2&eth3=2&time_server=0.europe.pool.ntp.org&other_prefix_allowed=on&dnsv6_server_activ=on&ipv6_pref=0&dns_rebind_list=&btnSave=
	;guest_enabled=on&eth0=2&eth1=2&eth2=2&eth3=2&time_server=0.europe.pool.ntp.org&time_server_activ=on&other_prefix_allowed=on&dnsv6_server_activ=on&ipv6_pref=0&dns_rebind_list=ff%0D%0Afds%0D%0Adf%0D%0Asdfd%0D%0A&btnSave=

	;read LAN1 mode
	#cs old
		;<input value="2" type="radio" name="eth0" id="uiOn_0_2">
		;<input type="radio" checked value="2" id="uiOn_0_2" name="eth0">

		;<input value="1" type="radio" name="eth0" id="uiOn_0_1">
		;<input type="radio" checked value="1" id="uiOn_0_1" name="eth0">

		If StringInStr($result, '<input type="radio" checked value="1" id="uiOn_0_1" name="eth0">') Then
		$lansettings = _FB_AddOrUpdateFieldIn2DArray($lansettings, 'eth0', '1')
		ElseIf StringInStr($result, '<input type="radio" checked value="2" id="uiOn_0_2" name="eth0">') Then
		$lansettings = _FB_AddOrUpdateFieldIn2DArray($lansettings, 'eth0', '2')
		Else
		_FB_Logfile("Error: eth0 setting not detected")
		$error = 1
		EndIf
	#ce old

	;<input value="2" type="radio" name="eth0" checked>
	;<input value="1" type="radio" name="eth0" checked>

	;<input value="2" type="radio" name="eth3" checked>
	;<input value="1" type="radio" name="eth3" checked>

	If StringInStr($result, '<input value="1" type="radio" name="eth0" checked>') Then
		$lansettings = _FB_AddOrUpdateFieldIn2DArray($lansettings, 'eth0', '1')
	ElseIf StringInStr($result, '<input value="2" type="radio" name="eth0" checked>') Then
		$lansettings = _FB_AddOrUpdateFieldIn2DArray($lansettings, 'eth0', '2')
	Else
		_FB_Logfile("Error: eth0 setting not detected")
		$error = 1
	EndIf


	;read LAN2 mode

	If StringInStr($result, '<input value="1" type="radio" name="eth1" checked>') Then
		$lansettings = _FB_AddOrUpdateFieldIn2DArray($lansettings, 'eth1', '1')
	ElseIf StringInStr($result, '<input value="2" type="radio" name="eth1" checked>') Then
		$lansettings = _FB_AddOrUpdateFieldIn2DArray($lansettings, 'eth1', '2')
	Else
		_FB_Logfile("Error: eth1 setting not detected")
		$error = 1
	EndIf


	;read LAN3 mode

	If StringInStr($result, '<input value="1" type="radio" name="eth2" checked>') Then
		$lansettings = _FB_AddOrUpdateFieldIn2DArray($lansettings, 'eth2', '1')
	ElseIf StringInStr($result, '<input value="2" type="radio" name="eth2" checked>') Then
		$lansettings = _FB_AddOrUpdateFieldIn2DArray($lansettings, 'eth2', '2')
	Else
		_FB_Logfile("Error: eth2 setting not detected")
		$error = 1
	EndIf


	;read LAN4 mode
	If StringInStr($result, '<input value="1" type="radio" name="eth3" checked>') Then
		$lansettings = _FB_AddOrUpdateFieldIn2DArray($lansettings, 'eth3', '1')
	ElseIf StringInStr($result, '<input value="2" type="radio" name="eth3" checked>') Then
		$lansettings = _FB_AddOrUpdateFieldIn2DArray($lansettings, 'eth3', '2')
	Else
		_FB_Logfile("Error: eth3 setting not detected")
		$error = 1
	EndIf

	;set_tr_064
	;changing this may restart the fritzbox
	;<input type="checkbox" id="uiViewSetTr064" name="set_tr_064" checked>
	If StringInStr($result, '<input type="checkbox" id="uiViewSetTr064" name="set_tr_064" checked>') Then
		$lansettings = _FB_AddOrUpdateFieldIn2DArray($lansettings, 'set_tr_064', 'on')
	ElseIf StringInStr($result, '<input type="checkbox" id="uiViewSetTr064" name="set_tr_064"') Then
		;$lansettings = _FB_AddOrUpdateFieldIn2DArray($lansettings, 'set_tr_064', 'off')
	Else
		_FB_Logfile("Error: set_tr_064 setting not detected")
		$error = 1
	EndIf

	;upnp_activ
	;<input type="checkbox" id="uiViewUpnpAktiv" name="upnp_activ" checked>
	If StringInStr($result, '<input type="checkbox" id="uiViewUpnpAktiv" name="upnp_activ" checked>') Then
		$lansettings = _FB_AddOrUpdateFieldIn2DArray($lansettings, 'upnp_activ', 'on')
	ElseIf StringInStr($result, '<input type="checkbox" id="uiViewUpnpAktiv" name="upnp_activ"') Then
		;$lansettings = _FB_AddOrUpdateFieldIn2DArray($lansettings, 'upnp_activ', 'off')
	Else
		_FB_Logfile("Error: upnp_activ setting not detected")
		$error = 1
	EndIf


	;use_broadcast
	;<input type="checkbox" id="uiView_UseBroadcast" name="use_broadcast" checked>
	If StringInStr($result, '<input type="checkbox" id="uiView_UseBroadcast" name="use_broadcast" checked>') Then
		$lansettings = _FB_AddOrUpdateFieldIn2DArray($lansettings, 'use_broadcast', 'on')
	ElseIf StringInStr($result, '<input type="checkbox" id="uiView_UseBroadcast" name="use_broadcast"') Then
		;$lansettings = _FB_AddOrUpdateFieldIn2DArray($lansettings, 'use_broadcast', 'off')
	Else
		_FB_Logfile("Error: use_broadcast setting not detected")
		$error = 1
	EndIf


	;read time_server setting
	;<input type="text" maxlength="120" id="uiViewTimeServerList" name="time_server" value="0.europe.pool.ntp.org">
	$matches = StringRegExp($result, 'name="time_server" value="(.*?)">', 1)
	If Not @error And StringStripWS($matches[0], 8) <> "" Then
		$lansettings = _FB_AddOrUpdateFieldIn2DArray($lansettings, 'time_server', StringStripWS($matches[0], 8))
	Else
		$lansettings = _FB_AddOrUpdateFieldIn2DArray($lansettings, 'time_server', '0.europe.pool.ntp.org')
		_FB_Logfile("Error: time_server setting not detected - setting default")
		$error = 1
	EndIf


	;read time_server_activ setting
	;<input type="checkbox" id="uiViewSetTimeServer" name="time_server_activ" checked>
	If StringInStr($result, '<input type="checkbox" id="uiViewSetTimeServer" name="time_server_activ" checked>') Then
		$lansettings = _FB_AddOrUpdateFieldIn2DArray($lansettings, 'time_server_activ', 'on')
	ElseIf StringInStr($result, '<input type="checkbox" id="uiViewSetTimeServer" name="time_server_activ"') Then
		;$lansettings = _FB_AddOrUpdateFieldIn2DArray($lansettings, 'time_server_activ', 'off')
	Else
		_FB_Logfile("Error: time_server_activ setting not detected")
		$error = 1
	EndIf

	;dns_rebind_list
	;dns_rebind_list=ff%0D%0Afds%0D%0Adf%0D%0Asdfd%0D%0A
	;<textarea id="uiDnsRebind" name="dns_rebind_list" cols="30" rows="5"></textarea>

	$res = StringRegExp($result, '(?s)<textarea.+?>(.*?)<', 3)
	If Not @error Then
		$res2 = StringReplace($res[0], @LF, '%0D%0A')
		_FB_Logfile("dns_rebind_list detected: " & $res2)
		$lansettings = _FB_AddOrUpdateFieldIn2DArray($lansettings, 'dns_rebind_list', $res2)
	ElseIf $res = "" Then
		;$lansettings = _FB_AddOrUpdateFieldIn2DArray($lansettings, 'dns_rebind_list', '')
		;do nothing
	Else
		_FB_Logfile("Error: dns_rebind_list setting not detected")
		$error = 1
	EndIf

	If $error <> 0 Then SetError(1)
	Return $lansettings
EndFunc   ;==>_FB_GetLANsettings

; Legacy function from _FB_Tools 1.650
Func _FB_SetLANsettings($lansettings)
	Local $sResult
	;guestlan off
	;xhr=1&sid=74bebd0d7fc447ca&lang=de&no_sidrenew=&eth0=2&eth1=2&eth2=2&eth3=2&set_tr_064=on&upnp_activ=on&time_server=0.europe.pool.ntp.org&time_server_activ=on&dns_rebind_list=&btnSave=&oldpage=%2Fnet%2Fnetwork_settings.lua

	;guest lan on
	;xhr=1&sid=74bebd0d7fc447ca&lang=de&no_sidrenew=&guest_enabled=on&eth0=2&eth1=2&eth2=2&eth3=2&set_tr_064=on&upnp_activ=on&time_server=0.europe.pool.ntp.org&time_server_activ=on&dns_rebind_list=&btnSave=&oldpage=%2Fnet%2Fnetwork_settings.lua

	Local $aTemplansettings[0][2]
	;POST /data.lua
	;xhr=1&sid=0daee4b0a1d712d1&lang=de&no_sidrenew=&guest_enabled=on&eth0=2&eth1=1&eth2=1&eth3=1&set_tr_064=on&upnp_activ=on&use_broadcast=on&time_server=0.europe.pool.ntp.org&time_server_activ=on&dns_rebind_list=&btnSave=&oldpage=%2Fnet%2Fnetwork_settings.lua

	;xhr=1&sid=0daee4b0a1d712d1&lang=de&no_sidrenew=
	$aTemplansettings = _FB_AddOrUpdateFieldIn2DArray($aTemplansettings, 'xhr', "1")
	$aTemplansettings = _FB_AddOrUpdateFieldIn2DArray($aTemplansettings, 'sid', _FB_GetSID())
	$aTemplansettings = _FB_AddOrUpdateFieldIn2DArray($aTemplansettings, 'lang', "de")
	$aTemplansettings = _FB_AddOrUpdateFieldIn2DArray($aTemplansettings, 'no_sidrenew', "")

	;&guest_enabled=on&eth0=2&eth1=1&eth2=1&eth3=1&set_tr_064=on&upnp_activ=on&use_broadcast=on&time_server=0.europe.pool.ntp.org&time_server_activ=on&dns_rebind_list=
	_ArrayConcatenate($aTemplansettings, $lansettings)

	;&btnSave=&oldpage=%2Fnet%2Fnetwork_settings.lua
	$aTemplansettings = _FB_AddOrUpdateFieldIn2DArray($aTemplansettings, 'btnSave', '')
	$aTemplansettings = _FB_AddOrUpdateFieldIn2DArray($aTemplansettings, 'oldpage', '%2Fnet%2Fnetwork_settings.lua')
	$sResult = _FB_PostForm('/data.lua', $aTemplansettings)
EndFunc   ;==>_FB_SetLANsettings

; Legacy function from _FB_Tools 1.650
Func _FB_GetTAM($tam = 0)
	Local $errorstate, $page, $result, $atam_name, $tempnums, $anums, $name, $number, $matches, $counter
	Local $atamsettings[0][2]
	$errorstate = 0
	;GET /fon_devices/edit_tam.lua?sid=ab75e37b58d0f6d9&TamNr=0&back_to_page=%2Ffon_devices%2Ffondevices_list.lua&popup_url=

	;sid=40fb88ba167ea83f&back_to_page=%2Ffon_devices%2Ffondevices_list.lua&TamNr=1

	$page = "/fon_devices/edit_tam.lua"
	Local $params[4][2] = [["sid", _FB_GetSID()], ['back_to_page', '%2Ffon_devices%2Ffondevices_list.lua'], ['TamNr', $tam], ['popup_url', '']]
	$result = _FB_GetRequest($page, $params)

	;_FB_LogFile($result)
	;tam_name
	;<label for="uiTamName">Name</label><input type="text" id="uiTamName" name="tam_name" data-prop-horizontal="true" data-prop-label-width="14" value="TAM Name">
	$atam_name = StringRegExp($result, 'name="tam_name" data-prop-horizontal="true" data-prop-label-width="14" value="(.*?)">', 1)
	If Not @error Then
		$atamsettings = _FB_AddOrUpdateFieldIn2DArray($atamsettings, 'tam_name', $atam_name[0])
	Else
		$errorstate = $errorstate + 1
	EndIf

	;call_delay
	#cs
		<option value="0" >sofort annehmen</option>
		<option value="5" >5 Sekunden</option>
		<option value="10" >10 Sekunden</option>
		<option value="15" >15 Sekunden</option>
		<option value="20" selected>20 Sekunden</option>
		<option value="25" >25 Sekunden</option>
		<option value="30" >30 Sekunden</option>
		<option value="35" >35 Sekunden</option>
		<option value="40" >40 Sekunden</option>
		<option value="45" >45 Sekunden</option>
		<option value="50" >50 Sekunden</option>
		<option value="55" >55 Sekunden</option>
		<option value="60" >60 Sekunden</option>
	#ce

	If StringInStr($result, '<option value="0" selected>sofort annehmen</option>') Then
		$atamsettings = _FB_AddOrUpdateFieldIn2DArray($atamsettings, 'call_delay', '0')
	ElseIf StringInStr($result, '<option value="5" selected>5 Sekunden</option>') Then
		$atamsettings = _FB_AddOrUpdateFieldIn2DArray($atamsettings, 'call_delay', '5')
	ElseIf StringInStr($result, '<option value="10" selected>10 Sekunden</option>') Then
		$atamsettings = _FB_AddOrUpdateFieldIn2DArray($atamsettings, 'call_delay', '10')
	ElseIf StringInStr($result, '<option value="15" selected>15 Sekunden</option>') Then
		$atamsettings = _FB_AddOrUpdateFieldIn2DArray($atamsettings, 'call_delay', '15')
	ElseIf StringInStr($result, '<option value="20" selected>20 Sekunden</option>') Then
		$atamsettings = _FB_AddOrUpdateFieldIn2DArray($atamsettings, 'call_delay', '20')
	ElseIf StringInStr($result, '<option value="25" selected>25 Sekunden</option>') Then
		$atamsettings = _FB_AddOrUpdateFieldIn2DArray($atamsettings, 'call_delay', '25')
	ElseIf StringInStr($result, '<option value="30" selected>30 Sekunden</option>') Then
		$atamsettings = _FB_AddOrUpdateFieldIn2DArray($atamsettings, 'call_delay', '30')
	ElseIf StringInStr($result, '<option value="35" selected>35 Sekunden</option>') Then
		$atamsettings = _FB_AddOrUpdateFieldIn2DArray($atamsettings, 'call_delay', '35')
	ElseIf StringInStr($result, '<option value="40" selected>40 Sekunden</option>') Then
		$atamsettings = _FB_AddOrUpdateFieldIn2DArray($atamsettings, 'call_delay', '40')
	ElseIf StringInStr($result, '<option value="45" selected>45 Sekunden</option>') Then
		$atamsettings = _FB_AddOrUpdateFieldIn2DArray($atamsettings, 'call_delay', '45')
	ElseIf StringInStr($result, '<option value="50" selected>50 Sekunden</option>') Then
		$atamsettings = _FB_AddOrUpdateFieldIn2DArray($atamsettings, 'call_delay', '50')
	ElseIf StringInStr($result, '<option value="55" selected>55 Sekunden</option>') Then
		$atamsettings = _FB_AddOrUpdateFieldIn2DArray($atamsettings, 'call_delay', '55')
	ElseIf StringInStr($result, '<option value="60" selected>60 Sekunden</option>') Then
		$atamsettings = _FB_AddOrUpdateFieldIn2DArray($atamsettings, 'call_delay', '60')
	Else
		$errorstate = $errorstate + 2
		;$atamsettings = _FB_AddOrUpdateFieldIn2DArray($atamsettings, 'call_delay', '0')
	EndIf



	;box HTML: "Der Anrufbeantworter nimmt folgende Anrufe entgegen: an alle Rufnummern" (answers calls to all numbers)
	;<input type="radio" id="uiAllNums" name="num_selection" value="all_nums" checked
	;num_selection=sel_nums or num_selection= also possible ?
	If StringInStr($result, '<input type="radio" id="uiAllNums" name="num_selection" value="all_nums" checked') Then
		$atamsettings = _FB_AddOrUpdateFieldIn2DArray($atamsettings, 'all_nums', 'all_nums')
	Else
		$atamsettings = _FB_AddOrUpdateFieldIn2DArray($atamsettings, 'all_nums', '')

		;box HTML: "Der Anrufbeantworter nimmt folgende Anrufe entgegen: an folgende Rufnummern" (answers calls to the following numbers)
		;<div id="uiOptionalNums" class="formular" style=""><input type="checkbox" id="uiNum_2" name="num_2" value="111111"  onclick="return OnCheckNum(this);"><label for="uiNum_2">111111</label><br><input type="checkbox" id="uiNum_3" name="num_3" value="222222" checked onclick="return OnCheckNum(this);"><label for="uiNum_3">222222</label><br><input type="checkbox" id="uiNum_4" name="num_4" value="333333"  onclick="return OnCheckNum(this);"><label for="uiNum_4">333333</label><br><input type="checkbox" id="uiNum_5" name="num_5" value="444444"  onclick="return OnCheckNum(this);"><label for="uiNum_5">444444</label><br><input type="checkbox" id="uiNum_6" name="num_6" value="555555"  onclick="return OnCheckNum(this);"><label for="uiNum_6">555555</label><br><input type="checkbox" id="uiNum_7" name="num_7" value="666666"  onclick="return OnCheckNum(this);"><label for="uiNum_7">666666</label><br><input type="checkbox" id="uiNum_8" name="num_8" value="777777"  onclick="return OnCheckNum(this);"><label for="uiNum_8">777777</label><br><input type="checkbox" id="uiNum_9" name="num_9" value="888888"  onclick="return OnCheckNum(this);"><label for="uiNum_9">888888</label><br><input type="checkbox" id="uiNum_10" name="num_10" value="999999"  onclick="return OnCheckNum(this);"><label for="uiNum_10">999999</label><br><input type="checkbox" id="uiNum_11" name="num_11" value="000000"  onclick="return OnCheckNum(this);"><label for="uiNum_11">000000</label><br></div></div></div>
		;extract checked numbers
		$tempnums = Textbetween($result, '<div id="uiOptionalNums" class="formular" style=""><input type="checkbox"', '</div></div></div>', 0, 1, 0, 1)
		$anums = StringSplit($tempnums, '<input type="checkbox"', 1)
		If @error Then
			$errorstate = $errorstate + 4
		Else
			For $counter = 1 To $anums[0]
				If StringInStr($anums[$counter], 'checked') Then
					;id="uiNum_3" name="num_3" value="222222" checked onclick="return OnCheckNum(this);"><label for="uiNum_3">222222</label><br>
					$name = Textbetween($anums[$counter], '" name="', '" value="', 0, 1, 0, 1)
					$number = Textbetween($anums[$counter], 'value="', '" checked', 0, 1, 0, 1)
					If $name <> "" And $number <> "" Then
						$atamsettings = _FB_AddOrUpdateFieldIn2DArray($atamsettings, $name, $number)
					Else
						$errorstate = $errorstate + 8
					EndIf
				EndIf
			Next
		EndIf

	EndIf

	;operation_mode
	#cs mode
		<input type="radio" name="operation_mode" value="rec" id="uiOperationModeRecord" onchange="return OnOperationMode(value);" checked>
		<input type="radio" name="operation_mode" value="only_msg" id="uiOperationModeOnlyMsg" onchange="return OnOperationMode(value);" >
		<input type="radio" name="operation_mode" value="timectrl" id="uiOperationModeTimeCtrl" onchange="return OnOperationMode(value);" >
	#ce mode

	If StringInStr($result, 'value="rec" id="uiOperationModeRecord" onchange="return OnOperationMode(value);" checked>') Then
		$atamsettings = _FB_AddOrUpdateFieldIn2DArray($atamsettings, 'operation_mode', 'rec')
	ElseIf StringInStr($result, 'value="only_msg" id="uiOperationModeOnlyMsg" onchange="return OnOperationMode(value);" checked>') Then
		$atamsettings = _FB_AddOrUpdateFieldIn2DArray($atamsettings, 'operation_mode', 'only_msg')
	ElseIf StringInStr($result, 'value="timectrl" id="uiOperationModeTimeCtrl" onchange="return OnOperationMode(value);" checked>') Then
		$atamsettings = _FB_AddOrUpdateFieldIn2DArray($atamsettings, 'operation_mode', 'timectrl')
	Else
		$errorstate = $errorstate + 16
	EndIf


	;rec_len
	#cs
		<option value="0" >Keine Zeitbegrenzung</option>
		<option value="60" selected>60 Sekunden</option>
		<option value="120" >120 Sekunden</option>
		<option value="180" >180 Sekunden</option>
	#ce

	If StringInStr($result, '<option value="0" selected>Keine Zeitbegrenzung</option>') Then
		$atamsettings = _FB_AddOrUpdateFieldIn2DArray($atamsettings, 'rec_len', '0')
	ElseIf StringInStr($result, '<option value="60" selected>60 Sekunden</option>') Then
		$atamsettings = _FB_AddOrUpdateFieldIn2DArray($atamsettings, 'rec_len', '60')
	ElseIf StringInStr($result, '<option value="120" selected>120 Sekunden</option>') Then
		$atamsettings = _FB_AddOrUpdateFieldIn2DArray($atamsettings, 'rec_len', '120')
	ElseIf StringInStr($result, '<option value="180" selected>180 Sekunden</option>') Then
		$atamsettings = _FB_AddOrUpdateFieldIn2DArray($atamsettings, 'rec_len', '180')
	Else
		$errorstate = $errorstate + 32
	EndIf

	$atamsettings = _FB_AddOrUpdateFieldIn2DArray($atamsettings, 'tam_func', 'on')

	;<input type="checkbox" id="uiEmailSend" name="email_send" onclick="OnEmailSend(this.checked);"checked >
	;email_send=on
	If StringInStr($result, '<input type="checkbox" id="uiEmailSend" name="email_send" onclick="OnEmailSend(this.checked);"checked >') Then
		$atamsettings = _FB_AddOrUpdateFieldIn2DArray($atamsettings, 'email_send', 'on')

		;<input type="checkbox" id="uiEmailSendDelCall" name="email_send_del_call" checked >
		;email_send_del_call=on
		If StringInStr($result, '<input type="checkbox" id="uiEmailSendDelCall" name="email_send_del_call" checked >') Then
			$atamsettings = _FB_AddOrUpdateFieldIn2DArray($atamsettings, 'email_send_del_call', 'on')
		ElseIf StringInStr($result, '<input type="checkbox" id="uiEmailSendDelCall" name="email_send_del_call" >') Then
			;
		Else
			$errorstate = $errorstate + 64
		EndIf

		;<input type="text" id="uiEmailAddr" name="email_addr" data-prop-horizontal="true" data-prop-label-width="14" value="test@tester.com"></div>
		;<input type="text" id="uiEmailAddr" name="email_addr" value="test@test.com"></div>
		;email_addr=someone%40some.com

		$matches = StringRegExp($result, 'name="email_addr" data-prop-horizontal="true" data-prop-label-width="14" value="([^"]*)"><', 1)
		If Not @error Then
			$atamsettings = _FB_AddOrUpdateFieldIn2DArray($atamsettings, 'email_addr', _FSBFB_UrlEncode($matches[0]))
		Else
			$errorstate = $errorstate + 128
		EndIf
	ElseIf StringInStr($result, '<input type="checkbox" id="uiEmailSend" name="email_send" onclick="OnEmailSend(this.checked);" >') Then
		;
	Else
		$errorstate = $errorstate + 256
	EndIf


	;fernabfrage
	;<input type="checkbox" id="uiUseRemote" name="use_remote" checked onclick="OnRemote(this.checked)">
	;<input type="checkbox" id="uiUseRemote" name="use_remote"  onclick="OnRemote(this.checked)">
	;use_remote=on
	If StringInStr($result, '<input type="checkbox" id="uiUseRemote" name="use_remote" checked onclick="OnRemote(this.checked)">') Then
		$atamsettings = _FB_AddOrUpdateFieldIn2DArray($atamsettings, 'use_remote', 'on')

		;pin
		;<input type="text" size="12" maxlength="4" id="uiPin" name="pin" onfocus="jxl.select(id);" value="1234" />
		;<input type="text" size="12" maxlength="4" id="uiPin" name="pin" onfocus="jxl.select(id);" value="" disabled/>
		;pin=1234
		$matches = StringRegExp($result, 'name="pin" onfocus="jxl.select\(id\);" value="(.*?)" ', 1)
		If Not @error Then
			If $matches[0] <> "" Then
				$atamsettings = _FB_AddOrUpdateFieldIn2DArray($atamsettings, 'pin', $matches[0])
			Else
				$errorstate = $errorstate + 512
			EndIf
		Else
			$errorstate = $errorstate + 1024
		EndIf

	ElseIf StringInStr($result, '<input type="checkbox" id="uiUseRemote" name="use_remote"  onclick="OnRemote(this.checked)">') Then
		;
	Else
		$errorstate = $errorstate + 2048
	EndIf

	$atamsettings = _FB_AddOrUpdateFieldIn2DArray($atamsettings, 'TamNr', $tam)
	$atamsettings = _FB_AddOrUpdateFieldIn2DArray($atamsettings, 'back_to_page', '%2Ffon_devices%2Ffondevices_list.lua')
	$atamsettings = _FB_AddOrUpdateFieldIn2DArray($atamsettings, 'popup_url', '')

	;no TAM timetable, existing timetable will be deleted
	;$atamsettings = _FB_AddOrUpdateFieldIn2DArray($atamsettings, 'timer_complete', '0')

	#cs

		;get data from this:
		;var gTimeData = [[new Period(new Moment(0,0,0), new Moment(0,24,0),'col1')][new Period(new Moment(1,0,0), new Moment(1,24,0),'col1')][new Period(new Moment(2,0,0), new Moment(2,8,0),'col2'),new Period(new Moment(2,8,0), new Moment(2,18,0),'col1'),new Period(new Moment(2,18,0), new Moment(2,24,0),'col2')][new Period(new Moment(3,0,0), new Moment(3,8,0),'col2'),new Period(new Moment(3,8,0), new Moment(3,18,0),'col1'),new Period(new Moment(3,18,0), new Moment(3,24,0),'col2')][new Period(new Moment(4,0,0), new Moment(4,8,0),'col2'),new Period(new Moment(4,8,0), new Moment(4,18,0),'col1'),new Period(new Moment(4,18,0), new Moment(4,24,0),'col2')],[],[]];

		;TBD: It works ok, but not for all possible combinations

		$matches = StringRegExp($result, 'var gTimeData \= (.*?)\;', 1)
		If @error Then
		$errorstate = 1
		Else

		$gTimeData = $matches[0]
		$matches = StringRegExp($gTimeData, "new Moment\((\d)\,(\d*?)\,(\d*?)\)\, new Moment\((\d)\,(\d*?)\,(\d*?)\)\,\'col(\d)\'\)", 3)
		If IsInt(UBound($matches) / 7) Then;we have matches and they are a multiple of 7 (7 items per match)
		Local $atimer_items[0][2]
		$last = (Floor(UBound($matches) / 7) * 7) - 6
		;ConsoleWrite($skipfirstandlast & @CRLF)
		For $counter = 1 To UBound($matches) Step 7
		;ConsoleWrite($counter & @CRLF)
		$hour1 = $matches[$counter]
		$minute1 = $matches[$counter + 1]
		$color1 = $matches[$counter + 5]
		If $color1 = 1 Then $color1 = 3
		$day1 = ConvertDay($matches[$counter - 1])
		If ($hour1 >= 0 And $hour1 <= 24) And ($minute1 = 0 Or $minute1 = 15 Or $minute1 = 30 Or $minute1 = 45) And ($color1 = 0 Or $color1 = 2 Or $color1 = 3) And ($day1 = 1 Or $day1 = 2 Or $day1 = 4 Or $day1 = 8 Or $day1 = 16 Or $day1 = 32 Or $day1 = 64) Then
		;ConsoleWrite("A:" & StringFormat("%02d", $hour1) & StringFormat("%02d", $minute1) & ";" & $color1 & ";" & $day1 & @CRLF)
		If StringFormat("%02d", $hour1) & StringFormat("%02d", $minute1) = "0000" And $counter >= 8 Then
		$hour4 = $matches[$counter - 7 + 3]
		$minute4 = $matches[$counter - 7 + 4]
		$color4 = 0
		If $color4 = 1 Then $color4 = 3
		$day4 = ConvertDay($matches[$counter - 7 + 2])
		ConsoleWrite("Day4: " & StringFormat("%02d", $hour4) & StringFormat("%02d", $minute4) & ";" & $color4 & @CRLF)
		;If Not (StringFormat("%02d", $hour4) & StringFormat("%02d", $minute4) = "2400" And StringFormat("%02d", $hour1) & StringFormat("%02d", $minute1) = "0000" And $color1 = $color4) Then
		If Not (StringFormat("%02d", $hour4) & StringFormat("%02d", $minute4) = "2400" And StringFormat("%02d", $hour1) & StringFormat("%02d", $minute1) = "0000") Then
		;add it
		;ConsoleWrite("Adding" & @CRLF)
		$day1 = $day1 + _FB_GetFieldDataIn2DArray($atimer_items, StringFormat("%02d", $hour1) & StringFormat("%02d", $minute1) & ";" & $color1)
		$atimer_items = _FB_AddOrUpdateFieldIn2DArray($atimer_items, StringFormat("%02d", $hour1) & StringFormat("%02d", $minute1) & ";" & $color1, $day1)
		Else
		;ConsoleWrite("Skipping" & @CRLF)
		EndIf
		Else
		;add it
		;ConsoleWrite("Adding" & @CRLF)
		$day1 = $day1 + _FB_GetFieldDataIn2DArray($atimer_items, StringFormat("%02d", $hour1) & StringFormat("%02d", $minute1) & ";" & $color1)
		$atimer_items = _FB_AddOrUpdateFieldIn2DArray($atimer_items, StringFormat("%02d", $hour1) & StringFormat("%02d", $minute1) & ";" & $color1, $day1)
		EndIf
		Else
		$errorstate = 1
		EndIf


		$hour2 = $matches[$counter + 3]
		$minute2 = $matches[$counter + 4]
		$color2 = 0
		If $color2 = 1 Then $color2 = 3
		$day2 = ConvertDay($matches[$counter + 2])
		If ($hour2 >= 0 And $hour2 <= 24) And ($minute2 = 0 Or $minute2 = 15 Or $minute2 = 30 Or $minute2 = 45) And ($color2 = 0 Or $color2 = 2 Or $color2 = 3) And ($day2 = 1 Or $day2 = 2 Or $day2 = 4 Or $day2 = 8 Or $day2 = 16 Or $day2 = 32 Or $day2 = 64) Then
		;ConsoleWrite("B:" & StringFormat("%02d", $hour2) & StringFormat("%02d", $minute2) & ";" & $color2 & ";" & $day2 & @CRLF)
		If StringFormat("%02d", $hour2) & StringFormat("%02d", $minute2) = "2400" And $counter <> $last Then;we have more elemtents
		$hour3 = $matches[$counter + 7]
		$minute3 = $matches[$counter + 7 + 1]
		$color3 = $matches[$counter + 7 + 5]
		If $color3 = 1 Then $color3 = 3
		$day3 = ConvertDay($matches[$counter + 7 + 2])
		;ConsoleWrite("Day3: " & StringFormat("%02d", $hour3) & StringFormat("%02d", $minute3) & ";" & $color3 & @CRLF)
		;If Not (StringFormat("%02d", $hour3) & StringFormat("%02d", $minute3) = "0000" And StringFormat("%02d", $hour2) & StringFormat("%02d", $minute2) = "2400" And $color2 = $color3) Then
		If Not (StringFormat("%02d", $hour3) & StringFormat("%02d", $minute3) = "0000" And StringFormat("%02d", $hour2) & StringFormat("%02d", $minute2) = "2400") Then
		;add it
		;ConsoleWrite("Adding" & @CRLF)
		$day2 = $day2 + _FB_GetFieldDataIn2DArray($atimer_items, StringFormat("%02d", $hour2) & StringFormat("%02d", $minute2) & ";" & $color2)
		$atimer_items = _FB_AddOrUpdateFieldIn2DArray($atimer_items, StringFormat("%02d", $hour2) & StringFormat("%02d", $minute2) & ";" & $color2, $day2)
		Else
		;ConsoleWrite("Skipping" & @CRLF)
		EndIf
		Else
		If $counter = $last And StringFormat("%02d", $hour2) & StringFormat("%02d", $minute2) = "2400" Then
		;add it
		;ConsoleWrite("Adding" & @CRLF)
		$day2 = $day2 + _FB_GetFieldDataIn2DArray($atimer_items, StringFormat("%02d", $hour2) & StringFormat("%02d", $minute2) & ";" & $color2)
		$atimer_items = _FB_AddOrUpdateFieldIn2DArray($atimer_items, StringFormat("%02d", $hour2) & StringFormat("%02d", $minute2) & ";" & $color2, $day2)
		EndIf
		EndIf
		Else
		$errorstate = 1
		EndIf
		Next
		For $counter = 0 To UBound($atimer_items) - 1
		$atamsettings = _FB_AddOrUpdateFieldIn2DArray($atamsettings, 'timer_item_' & $counter, _FSBFB_UrlEncode($atimer_items[$counter][0] & ";" & $atimer_items[$counter][1]))
		Next
		Else
		;no matches, but this is no error, maybe we have an empty timetable
		EndIf
		EndIf

	#ce
	If $errorstate <> 0 Then
		_FB_LogFile("Error: " & $errorstate)
		SetError(1)
	EndIf
	Return $atamsettings
EndFunc   ;==>_FB_GetTAM

; Legacy function from _FB_Tools 1.650
Func _FB_SetTAM($aTAM)
	Local $sResult
	Local $aTempTAMsettings[0][2]
	;POST /data.lua
	;xhr=1&sid=a02781563aa10382&lang=de&no_sidrenew=&tam_name=Anrufbeantworter+2&call_delay=20&operation_mode=rec&rec_len=60&tam_func=on&TamNr=1&back_to_page=%2Ffon_devices%2Ffondevices_list.lua&popup_url=&timer_item_0=0000%3B2%3B1&timer_item_1=0800%3B3%3B31&timer_item_2=1800%3B2%3B31&timer_item_3=2400%3B0%3B16&apply=&oldpage=%2Ffon_devices%2Fedit_tam.lua

	;xhr=1&sid=a02781563aa10382&lang=de&no_sidrenew=&
	$aTempTAMsettings = _FB_AddOrUpdateFieldIn2DArray($aTempTAMsettings, 'xhr', "1")
	$aTempTAMsettings = _FB_AddOrUpdateFieldIn2DArray($aTempTAMsettings, 'sid', _FB_GetSID())
	$aTempTAMsettings = _FB_AddOrUpdateFieldIn2DArray($aTempTAMsettings, 'lang', "de")
	$aTempTAMsettings = _FB_AddOrUpdateFieldIn2DArray($aTempTAMsettings, 'no_sidrenew', "")
	_ArrayConcatenate($aTempTAMsettings, $aTAM)
	;apply=&oldpage=%2Ffon_devices%2Fedit_tam.lua
	$aTempTAMsettings = _FB_AddOrUpdateFieldIn2DArray($aTempTAMsettings, 'apply', "")
	$aTempTAMsettings = _FB_AddOrUpdateFieldIn2DArray($aTempTAMsettings, 'oldpage', "%2Ffon_devices%2Fedit_tam.lua")

	$sResult = _FB_PostForm('/data.lua', $aTempTAMsettings)
	;ConsoleWrite($sResult & @CRLF)
EndFunc   ;==>_FB_SetTAM

; Legacy function from _FB_Tools 1.650
Func _FB_ConvertDay($iday) ;for TAM timetable
	If $iday = 0 Then
		Return 1
	ElseIf $iday = 1 Then
		Return 2
	ElseIf $iday = 2 Then
		Return 4
	ElseIf $iday = 3 Then
		Return 8
	ElseIf $iday = 4 Then
		Return 16
	ElseIf $iday = 5 Then
		Return 32
	ElseIf $iday = 6 Then
		Return 64
	Else
		SetError(1)
		Return ""
	EndIf
EndFunc   ;==>_FB_ConvertDay

; Legacy function from _FB_Tools 1.650
Func _FB_FileHasAudioExtensions($sFileandpath)
	; *.aac;*.aif;*.flac;*.iff;*.m4a;*.m4b;*.mid;*.midi;*.mp3;*.mpa;*.mpc;*.oga;*.ogg;*.ra;*.ram;*.snd;*.wav;*.wma
	Local $sDrive = "", $sDir = "", $sFileName = "", $sExtension = ""
	_PathSplit($sFileandpath, $sDrive, $sDir, $sFileName, $sExtension)

	$sExtension = StringLower($sExtension) ;just in case

	If $sExtension = ".aac" Or $sExtension = ".aif" Or $sExtension = ".flac" Or $sExtension = ".iff" Or _
			$sExtension = ".m4a" Or $sExtension = ".m4b" Or $sExtension = ".mid" Or $sExtension = ".midi" Or $sExtension = ".mp3" Or _
			$sExtension = ".mpa" Or $sExtension = ".mpc" Or $sExtension = ".oga" Or $sExtension = ".ogg" Or $sExtension = ".ra" Or _
			$sExtension = ".ram" Or $sExtension = ".snd" Or $sExtension = ".wav" Or $sExtension = ".wma" Then
		Return 1
	Else
		Return 0
	EndIf
EndFunc   ;==>_FB_FileHasAudioExtensions

; internal: old web interface variant (outgoing call barrings)
Func __FBLegacy_GetBlacklist()
	Local $iErrorfound, $sResult, $sStarttag, $sEndtag, $sTempresult, $aMatches, $iCounter, $aTempbl
	Local $aBlacklist[0][3]
	$iErrorfound = 0

	;POST /data.lua
	;xhr=1&sid=74bebd0d7fc447ca&lang=de&no_sidrenew=&page=callLock
	Local $aParams[5][2] = [["xhr", "1"], ["sid", _FB_GetSID()], ["lang", "de"], ["no_sidrenew", ""], ["page", "callLock"]]
	$sResult = _FB_PostForm('/data.lua', $aParams)
	If Not StringInStr($sResult, "Es sind keine Rufsperren eingerichtet") Then
		;start is the first "<tr><td datalabel"
		;end is the last "</button></td></tr>"
		$sStarttag = "<tr><td datalabel"
		$sEndtag = "</button></td></tr>"
		$sTempresult = "<td datalabel" & TextBetween($sResult, $sStarttag, $sEndtag)
		If Not @error Then
			$aTempbl = StringSplit($sTempresult, "<tr>", 1)
			If Not @error Then
				ReDim $aBlacklist[$aTempbl[0]][3]
				For $iCounter = 1 To $aTempbl[0]
					;ConsoleWrite($iCounter & @CRLF)
					;<td datalabel="" class="name">Ankommende Rufe</td><td datalabel="Rufart">08000159159</td><td datalabel="Bezeichnung"></td><td class="btncolumn" datalabel=""><button type="submit" class="icon edit" id="edit_CallerIDActions2" name="edit" value="CallerIDActions2" title="Bearbeiten"></button><button type="submit" class="icon delete" id="delete_CallerIDActions2" name="delete" value="CallerIDActions2" title="Löschen" onclick="return OnDelete(this)"></button></td></tr>
					;in or out
					;<td datalabel="" class="name">Ankommende Rufe</td>
					;ConsoleWrite($aTempbl[$icounter] & @CRLF)
					$aMatches = StringRegExp($aTempbl[$iCounter], '<td datalabel="" class="name">(.*?)<\/td>', 1)
					If Not @error Then
						If $aMatches[0] = "Ankommende Rufe" Then
							$aBlacklist[$iCounter - 1][0] = "in"
						ElseIf $aMatches[0] = "Ausgehende Rufe" Then
							$aBlacklist[$iCounter - 1][0] = "out"
						Else
							$iErrorfound = 1
						EndIf
					Else
						$iErrorfound = 1
					EndIf

					If $aBlacklist[$iCounter - 1][0] = "out" Then
						;<td datalabel="Rufnummer / Bereich">
						$aMatches = StringRegExp($aTempbl[$iCounter], '<td datalabel="Rufnummer \/ Bereich">(.*?)<\/td>', 1)
						If Not @error Then
							$aBlacklist[$iCounter - 1][1] = $aMatches[0]
						Else
							$iErrorfound = 1
						EndIf
					ElseIf $aBlacklist[$iCounter - 1][0] = "in" Then
						;<td datalabel="Rufart">08000159159</td>
						$aMatches = StringRegExp($aTempbl[$iCounter], '<td datalabel="Rufart">(.*?)<\/td>', 1)
						If Not @error Then
							$aBlacklist[$iCounter - 1][1] = $aMatches[0]
						Else
							$iErrorfound = 1
						EndIf
					Else
						$iErrorfound = 1
					EndIf
					;name
					;<td datalabel="Bezeichnung"></td>
					$aMatches = StringRegExp($aTempbl[$iCounter], '<td datalabel="Name">(.*?)<\/td>', 1)
					If Not @error Then
						$aBlacklist[$iCounter - 1][2] = $aMatches[0]
					Else
						$iErrorfound = 1
					EndIf
					#cs
						;id
						;name="edit" value="CallerIDActions2" title="
						$aMatches = StringRegExp($aTempbl[$iCounter], 'name="edit" value="CallerIDActions(.*?)" title="', 1)
						If Not @error Then
						$aBlacklist[$iCounter-1][3] = $aMatches[0]
						Else
						$iErrorfound=1
						EndIf
					#ce
				Next
			Else
				$iErrorfound = 1
			EndIf
		Else
			$iErrorfound = 1
		EndIf
		If $iErrorfound = 1 Then SetError(1)
		Return $aBlacklist
	Else
		Return $aBlacklist
	EndIf
EndFunc   ;==>__FBLegacy_GetBlacklist

; internal: old web interface variant (outgoing call barrings)
Func __FBLegacy_UnBlacklist($sNumber, $sMode = "in")
	Local $bFound, $aTempblacklist, $sResult, $iCounter
	If $sNumber <> "" And ($sMode = "in" Or $sMode = "out") Then
		$bFound = 0
		;get blacklist
		$aTempblacklist = __FBLegacy_GetBlacklist()
		For $iCounter = 0 To UBound($aTempblacklist) - 1
			ConsoleWrite($iCounter & @CRLF)
			;find number
			If $aTempblacklist[$iCounter][1] = $sNumber And $aTempblacklist[$iCounter][0] = $sMode Then
				$bFound = 1
				ExitLoop
			EndIf
		Next

		If $bFound = 1 Then
			;delete the found entry node using _FB_UnBlacklistbyCallerIDActions($node)
			;node can be CallerIDActionsXX (XX is a number from 0-99) or GroupXX (XX is a number from 0-99)
			;POST /data.lua xhr=1&sid=411b0c0cd575429a&lang=de&no_sidrenew=&delete=CallerIDActions1&oldpage=%2Ffon_num%2Fsperre.lua
			Local $aParams[13][2] = [["xhr", "1"], ["sid", _FB_GetSID()], ["lang", "de"], ["no_sidrenew", ""], ['delete', 'CallerIDActions' & $iCounter], ["oldpage", "%2Ffon_num%2Fsperre.lua"]]
			$sResult = _FB_PostForm('/data.lua', $aParams)
			Return 1 ;found and removed (not verified) - verify yourself by using __FBLegacy_GetBlacklist() if needed
		Else
			SetError(1)
			Return 0 ;not found
		EndIf
	Else
		SetError(2)
		Return 0
	EndIf
EndFunc   ;==>__FBLegacy_UnBlacklist

; internal: old web interface variant (outgoing call barrings)
Func __FBLegacy_Blacklist($sNumber, $sMode = "in", $sName = "", $sKind = 'rufnummer')
	Local $sResult
	;POST /data.lua xhr=1&sid=411b0c0cd575429a&lang=de&no_sidrenew=&mode_call=_in&rule_kind=rufnummer&rule_number=111111&name=Test&telbook=*0&current_rule=&current_mode=_new&backend_validation=false&apply=&oldpage=%2Ffon_num%2Fsperre_edit.lua
	If ($sMode = "in" And _
			($sKind = "rufnummer" Or $sKind = "ohne")) Or _ ;incoming calls
			($sMode = "out" And _
			($sKind = "rufnummer" Or $sKind = "mobile" Or $sKind = "ortsnetz" Or $sKind = "national" Or $sKind = "international" Or $sKind = "sonderrufnrn" Or $sKind = "auskunft")) Then ;outgoing calls

		Local $aParams[13][2] = [["xhr", "1"], ["sid", _FB_GetSID()], ["no_sidrenew", ""], ['mode_call', "_" & $sMode], ['rule_kind', $sKind], ['rule_number', $sNumber], ["name", $sName], ["telbook", "*0"], ['current_rule', ''], ['current_mode', '_new'], ['backend_validation', 'false'], ['apply', ''], ["oldpage", "%2Ffon_num%2Fsperre_edit.lua"]]
		$sResult = _FB_PostForm('/data.lua', $aParams)
		Return 1 ;not verified
	Else
		SetError(1)
		Return 0
	EndIf
EndFunc   ;==>__FBLegacy_Blacklist

#EndRegion Legacy (unchanged from _FB_Tools v1.650, web interface HTML, only variable declarations added)
