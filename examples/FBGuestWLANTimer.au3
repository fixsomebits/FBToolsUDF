#Region ;**** Directives created by AutoIt3Wrapper_GUI ****
#AutoIt3Wrapper_UseUpx=n
#AutoIt3Wrapper_Res_Fileversion=1.4.2.0
#AutoIt3Wrapper_Res_ProductVersion=1.4.2.0
#AutoIt3Wrapper_Res_Description=FixSomeBits FBGuestWLANTimer - Switch on the FRITZ!Box guest WLAN for a limited time
#AutoIt3Wrapper_Res_ProductName=FixSomeBits FBGuestWLANTimer
#AutoIt3Wrapper_Res_CompanyName=fixsomebits
#AutoIt3Wrapper_Res_LegalCopyright=(c) 2026 Markus Debus
#AutoIt3Wrapper_Res_Language=1033
#EndRegion ;**** Directives created by AutoIt3Wrapper_GUI ****
; Note on the version directives: always increase Res_ProductVersion together with Res_Fileversion.
; With #AutoIt3Wrapper_Res_Fileversion_AutoIncrement=y only the file version is increased automatically - the product version
; then falls behind and has to be updated by hand.

; SPDX-License-Identifier: GPL-3.0-or-later
; ===============================================================================================================================
; FBGuestWLANTimer - "party mode": switches the guest WLAN on, shows network name and password in large letters (e.g. on a
;                      screen for the guests) and switches it off again after the set time.
;
; Usage .........: FBGuestWLANTimer.exe [minutes]      (default 120, INI [GuestWLANTimer] minutes=)
; Buttons .......: +30 min, -30 min, "Off now". Closing the window asks whether the guest WLAN should be switched off.
; Requirements ..: user with the right "FRITZ!Box settings"; reading the password needs "restricted settings for apps"
;                  (otherwise only the network name is shown).
; ===============================================================================================================================

#include <GUIConstantsEx.au3>
#include <StaticConstants.au3>
#include <WindowsConstants.au3>
#include "_FBExampleCommon.au3"

Opt("GUIOnEventMode", 0)

Global $g_iMinutes = Int(_Example_Setting("GuestWLANTimer", "minutes", 120))
If $CmdLine[0] >= 1 And Int($CmdLine[1]) > 0 Then $g_iMinutes = Int($CmdLine[1])

If Not _Example_Open() Then Exit -1
Exit Main()

Func Main()
	; switch on and read the access data
	If Not _FSBFB_GuestWLAN_SetEnable(True) Then
		MsgBox(48, "Guest WLAN", "Guest WLAN could not be switched on:" & @CRLF & _FSBFB_GetLastError(), 30)
		_FSBFB_Close()
		Return 1
	EndIf
	Local $sSSID = _FSBFB_GetValue(_FSBFB_GuestWLAN_GetInfo(), "NewSSID", "?")
	Local $sPassword = _FSBFB_WLAN_GetPassword(_FSBFB_WLAN_GetGuestIndex())
	If @error Then $sPassword = "(not readable - see the box)"
	_FSBFB_Log("Guest WLAN '" & $sSSID & "' switched on for " & $g_iMinutes & " minutes")

	; window
	Local $hGUI = GUICreate("Guest WLAN", 640, 360, -1, -1, BitOR($WS_CAPTION, $WS_SYSMENU, $WS_MINIMIZEBOX))
	GUISetBkColor(0xFFFFFF)
	GUICtrlCreateLabel("Welcome! Our guest WLAN:", 20, 15, 600, 30, $SS_CENTER)
	GUICtrlSetFont(-1, 16)
	GUICtrlCreateLabel("Network", 20, 60, 600, 22, $SS_CENTER)
	GUICtrlSetColor(-1, 0x808080)
	GUICtrlCreateLabel($sSSID, 20, 82, 600, 50, $SS_CENTER)
	GUICtrlSetFont(-1, 28, 700)
	GUICtrlCreateLabel("Password", 20, 140, 600, 22, $SS_CENTER)
	GUICtrlSetColor(-1, 0x808080)
	GUICtrlCreateLabel($sPassword, 20, 162, 600, 50, $SS_CENTER)
	GUICtrlSetFont(-1, 28, 700, 0, "Consolas")
	Local $idRemain = GUICtrlCreateLabel("", 20, 230, 600, 30, $SS_CENTER)
	GUICtrlSetFont(-1, 14)
	Local $idMinus = GUICtrlCreateButton("-30 min", 120, 290, 120, 40)
	Local $idPlus = GUICtrlCreateButton("+30 min", 260, 290, 120, 40)
	Local $idOff = GUICtrlCreateButton("Off now", 400, 290, 120, 40)
	GUISetState(@SW_SHOW)

	Local $iEnd = TimerInit(), $iTotalMs = $g_iMinutes * 60000, $sLast = "", $bSwitchOff = True
	While 1
		Local $iLeft = $iTotalMs - TimerDiff($iEnd)
		If $iLeft <= 0 Then ExitLoop
		Local $sRemain = StringFormat("Available for another %d:%02d h", Int($iLeft / 3600000), Mod(Int($iLeft / 60000), 60))
		If $sRemain <> $sLast Then
			GUICtrlSetData($idRemain, $sRemain)
			$sLast = $sRemain
		EndIf
		Switch GUIGetMsg()
			Case $idPlus
				$iTotalMs += 30 * 60000
			Case $idMinus
				$iTotalMs -= 30 * 60000
			Case $idOff
				ExitLoop
			Case $GUI_EVENT_CLOSE
				$bSwitchOff = (MsgBox(36, "Guest WLAN", "Switch the guest WLAN off now?" & @CRLF & _
						"(No = leave it on, the script ends anyway)", 0, $hGUI) = 6)
				ExitLoop
		EndSwitch
	WEnd
	GUIDelete($hGUI)

	Local $iExit = 0
	If $bSwitchOff Then
		If _FSBFB_GuestWLAN_SetEnable(False) Then
			_FSBFB_Log("Guest WLAN switched off")
		Else
			_FSBFB_Log("Guest WLAN could not be switched off: " & _FSBFB_GetLastError(), $FSBFB_LOG_ERROR)
			MsgBox(48, "Guest WLAN", "Guest WLAN could NOT be switched off:" & @CRLF & _FSBFB_GetLastError(), 60)
			$iExit = 1
		EndIf
	EndIf
	_FSBFB_Close()
	Return $iExit
EndFunc   ;==>Main
