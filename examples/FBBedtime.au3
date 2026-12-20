#Region ;**** Directives created by AutoIt3Wrapper_GUI ****
#AutoIt3Wrapper_UseUpx=n
#AutoIt3Wrapper_Res_Fileversion=1.4.2.0
#AutoIt3Wrapper_Res_ProductVersion=1.4.2.0
#AutoIt3Wrapper_Res_Description=FixSomeBits FBBedtime - Block or allow internet access of selected devices via the FRITZ!Box
#AutoIt3Wrapper_Res_ProductName=FixSomeBits FBBedtime
#AutoIt3Wrapper_Res_CompanyName=fixsomebits
#AutoIt3Wrapper_Res_LegalCopyright=(c) 2026 Markus Debus
#AutoIt3Wrapper_Res_Language=1033
#EndRegion ;**** Directives created by AutoIt3Wrapper_GUI ****
; Note on the version directives: always increase Res_ProductVersion together with Res_Fileversion.
; With #AutoIt3Wrapper_Res_Fileversion_AutoIncrement=y only the file version is increased automatically - the product version
; then falls behind and has to be updated by hand.

; SPDX-License-Identifier: GPL-3.0-or-later
; ===============================================================================================================================
; FBBedtime - "Dinner's ready!" / "Bedtime!": blocks the internet access of a group of devices with one click and
;               allows it again later. For fixed daily times the time limits of the FRITZ!Box parental control are the
;               better choice - this is for spontaneous use, a desktop shortcut or a scheduled task.
;
; Usage .........: FBBedtime.exe block [group]    block internet access
;                  FBBedtime.exe allow [group]    allow internet access again
;                  FBBedtime.exe status [group]   show the current state
;                  FBBedtime.exe auto [group]     block or allow depending on the time window blockfrom/allowfrom
;                  FBBedtime.exe                  small window with the buttons Block / Allow
; INI ...........: [Bedtime]  (or [Bedtime_<group>] for further groups, e.g. "FBBedtime.exe block kids")
;                  Tablet Lisa=AA:BB:CC:DD:EE:01     name=MAC address (the current IP is determined via the box)
;                  Console=AA:BB:CC:DD:EE:02
;                  blockfrom=21:00                   only for "auto"
;                  allowfrom=06:30
; Requirements ..: user with the right "FRITZ!Box settings". The device must be known to the box (home network list).
; Exit code .....: 0 = OK, 1 = at least one device failed, -1 = error
; ===============================================================================================================================

#include <GUIConstantsEx.au3>
#include "_FBExampleCommon.au3"

Global $g_sAction = ($CmdLine[0] >= 1) ? StringLower($CmdLine[1]) : "gui"
Global $g_sSection = ($CmdLine[0] >= 2) ? "Bedtime_" & $CmdLine[2] : "Bedtime"

If Not _Example_Open() Then Exit -1
Global $g_aDevices = ReadDevices()
If UBound($g_aDevices) = 0 Then
	MsgBox(48, "FBBedtime", "No devices configured in section [" & $g_sSection & "] of" & @CRLF & _Example_IniPath(), 30)
	_FSBFB_Close()
	Exit -1
EndIf

Global $g_iExit = 0
Switch $g_sAction
	Case "block"
		$g_iExit = SetAll(False)
	Case "allow"
		$g_iExit = SetAll(True)
	Case "status"
		MsgBox(64, "FBBedtime", StatusText(), 60)
	Case "auto"
		$g_iExit = SetAll(Not IsBlockTime())
	Case Else
		ShowGUI()
EndSwitch
_FSBFB_Close()
Exit $g_iExit

; Devices of the section as 2D array [name][MAC]
Func ReadDevices()
	Local $aOut[0][2]
	Local $aSec = IniReadSection(_Example_IniPath(), $g_sSection)
	If @error Then Return $aOut
	For $i = 1 To $aSec[0][0]
		If Not StringRegExp($aSec[$i][1], "^\s*([0-9A-Fa-f]{2}[:-]?){5}[0-9A-Fa-f]{2}\s*$") Then ContinueLoop
		ReDim $aOut[UBound($aOut) + 1][2]
		$aOut[UBound($aOut) - 1][0] = $aSec[$i][0]
		$aOut[UBound($aOut) - 1][1] = StringStripWS($aSec[$i][1], 3)
	Next
	Return $aOut
EndFunc   ;==>ReadDevices

; Current IPv4 address of a device by MAC ("" if unknown)
Func DeviceIP($sMAC)
	Local $aRes = _FSBFB_Hosts_GetByMAC($sMAC)
	If @error Then Return ""
	Return _FSBFB_GetValue($aRes, "NewIPAddress")
EndFunc   ;==>DeviceIP

Func SetAll($bAllow)
	Local $iFailed = 0
	For $i = 0 To UBound($g_aDevices) - 1
		Local $sIP = DeviceIP($g_aDevices[$i][1])
		If $sIP = "" Then
			_FSBFB_Log($g_aDevices[$i][0] & ": device/IP not known to the box", $FSBFB_LOG_ERROR)
			$iFailed += 1
			ContinueLoop
		EndIf
		If _FSBFB_Hosts_SetInternetAccess($sIP, $bAllow) Then
			_FSBFB_Log($g_aDevices[$i][0] & " (" & $sIP & "): internet " & ($bAllow ? "allowed" : "blocked"))
		Else
			_FSBFB_Log($g_aDevices[$i][0] & ": " & _FSBFB_GetLastError(), $FSBFB_LOG_ERROR)
			$iFailed += 1
		EndIf
	Next
	Return ($iFailed > 0) ? 1 : 0
EndFunc   ;==>SetAll

Func StatusText()
	Local $sOut = ""
	For $i = 0 To UBound($g_aDevices) - 1
		Local $sIP = DeviceIP($g_aDevices[$i][1]), $sState = "unknown (device not in the home network list)"
		If $sIP <> "" Then
			Local $aRes = _FSBFB_Hosts_GetInternetAccess($sIP)
			$sState = @error ? "error: " & _FSBFB_GetLastError() : ((_FSBFB_GetValue($aRes, "NewDisallow") = "1") ? "BLOCKED" : "allowed")
		EndIf
		$sOut &= $g_aDevices[$i][0] & ":  " & $sState & @CRLF
	Next
	Return $sOut
EndFunc   ;==>StatusText

; True if the current time is in the window blockfrom..allowfrom (also across midnight)
Func IsBlockTime()
	Local $iFrom = HHMM(IniRead(_Example_IniPath(), $g_sSection, "blockfrom", "21:00"))
	Local $iTo = HHMM(IniRead(_Example_IniPath(), $g_sSection, "allowfrom", "06:30"))
	Local $iNow = @HOUR * 60 + @MIN
	If $iFrom <= $iTo Then Return ($iNow >= $iFrom And $iNow < $iTo)
	Return ($iNow >= $iFrom Or $iNow < $iTo)
EndFunc   ;==>IsBlockTime

Func HHMM($s)
	Local $a = StringSplit($s, ":")
	If $a[0] < 2 Then Return 0
	Return Int($a[1]) * 60 + Int($a[2])
EndFunc   ;==>HHMM

Func ShowGUI()
	Local $hGUI = GUICreate("FBBedtime", 420, 300)
	Local $idList = GUICtrlCreateEdit(StatusText(), 10, 10, 400, 190, 0x0804) ; ES_READONLY + ES_MULTILINE
	GUICtrlSetFont(-1, 11)
	Local $idBlock = GUICtrlCreateButton("Block internet", 10, 215, 195, 70)
	GUICtrlSetFont(-1, 14, 700)
	Local $idAllow = GUICtrlCreateButton("Allow internet", 215, 215, 195, 70)
	GUICtrlSetFont(-1, 14, 700)
	GUISetState(@SW_SHOW)
	While 1
		Local $iMsg = GUIGetMsg()
		Switch $iMsg
			Case $GUI_EVENT_CLOSE
				ExitLoop
			Case $idBlock, $idAllow
				Local $bAllow = ($iMsg = $idAllow)
				GUICtrlSetData($idList, "Please wait ...")
				$g_iExit = SetAll($bAllow)
				GUICtrlSetData($idList, StatusText())
		EndSwitch
	WEnd
	GUIDelete($hGUI)
EndFunc   ;==>ShowGUI
