#Region ;**** Directives created by AutoIt3Wrapper_GUI ****
#AutoIt3Wrapper_UseUpx=n
#AutoIt3Wrapper_Res_Fileversion=1.4.2.0
#AutoIt3Wrapper_Res_ProductVersion=1.4.2.0
#AutoIt3Wrapper_Res_Description=FixSomeBits FBFindMyHandset - Let a lost DECT handset ring via the FRITZ!Box
#AutoIt3Wrapper_Res_ProductName=FixSomeBits FBFindMyHandset
#AutoIt3Wrapper_Res_CompanyName=fixsomebits
#AutoIt3Wrapper_Res_LegalCopyright=(c) 2026 Markus Debus
#AutoIt3Wrapper_Res_Language=1033
#EndRegion ;**** Directives created by AutoIt3Wrapper_GUI ****
; Note on the version directives: always increase Res_ProductVersion together with Res_Fileversion.
; With #AutoIt3Wrapper_Res_Fileversion_AutoIncrement=y only the file version is increased automatically - the product version
; then falls behind and has to be updated by hand.

; SPDX-License-Identifier: GPL-3.0-or-later
; ===============================================================================================================================
; FBFindMyHandset - the handset is somewhere between the sofa cushions again? Select it, click "Ring" - and follow the sound.
;
; How it works ..: The dialing aid (click to dial) of the box first rings the selected phone and only dials after it has been
;                  picked up. So the selected handset rings until it is found (or the time is up). If someone picks it up,
;                  it dials $FOUND_NUMBER: by default **9, i.e. all other handsets ring - "Found it!" for the whole family.
;                  Afterwards the previously configured click-to-dial phone is restored.
; Usage .........: FBFindMyHandset.exe                         window with all phones
;                  FBFindMyHandset.exe "DECT: Mobilteil 1"     rings this phone directly ($RING_SECONDS seconds)
; Requirements ..: "Telephony > Calls > Dialing aid" enabled in the box, user with telephony rights.
; ===============================================================================================================================

#include <GUIConstantsEx.au3>
#include "_FBExampleCommon.au3"

Global Const $FOUND_NUMBER = "**9"     ; dialed when the found handset is picked up (**9 = internal call to all handsets)
Global Const $RING_SECONDS = 45

If Not _Example_Open() Then Exit -1
Global $g_sPrevPhone = _FSBFB_DialGetPhone()   ; restored at the end ("" if not readable)

If $CmdLine[0] >= 1 Then
	RingPhone($CmdLine[1], 0)
Else
	ShowGUI()
EndIf
If $g_sPrevPhone <> "" Then _FSBFB_DialSetPhone($g_sPrevPhone)
_FSBFB_Close()

; Rings $sPhone for $RING_SECONDS (or until "Found it!" is pressed in the window $idStatus belongs to)
Func RingPhone($sPhone, $idStatus, $idStop = 0)
	If Not _FSBFB_Dial($FOUND_NUMBER, $sPhone) Then
		Local $sErr = "Ringing failed: " & _FSBFB_GetLastError() & @CRLF & "(Dialing aid enabled in the box?)"
		If $idStatus Then
			GUICtrlSetData($idStatus, $sErr)
		Else
			MsgBox(48, "FBFindMyHandset", $sErr, 30)
		EndIf
		Return 0
	EndIf
	_FSBFB_Log("Ringing " & $sPhone)
	Local $hTimer = TimerInit(), $iLeft = -1
	While TimerDiff($hTimer) < $RING_SECONDS * 1000
		If $idStatus Then
			Local $iNow = Int($RING_SECONDS - TimerDiff($hTimer) / 1000)
			If $iNow <> $iLeft Then
				$iLeft = $iNow
				GUICtrlSetData($idStatus, "Ringing " & $sPhone & " ... " & $iLeft & " s" & @CRLF & "Listen carefully!")
			EndIf
			Local $iMsg = GUIGetMsg()
			If $iMsg = $idStop Or $iMsg = $GUI_EVENT_CLOSE Then ExitLoop
		Else
			Sleep(200)
		EndIf
	WEnd
	_FSBFB_DialHangup()   ; stops ringing - unless the handset has already been picked up
	If $idStatus Then GUICtrlSetData($idStatus, "Done. Found it?")
	Return 1
EndFunc   ;==>RingPhone

Func ShowGUI()
	Local $aPorts = _FSBFB_GetPhonePorts()
	If @error Or UBound($aPorts) = 0 Then
		MsgBox(48, "FBFindMyHandset", "No phones found: " & _FSBFB_GetLastError(), 30)
		Return
	EndIf
	Local $hGUI = GUICreate("Where is my handset?", 360, 330)
	GUICtrlCreateLabel("Which phone is missing?", 10, 10, 340, 20)
	Local $idList = GUICtrlCreateList("", 10, 32, 340, 160)
	For $i = 0 To UBound($aPorts) - 1
		If StringInStr($aPorts[$i], "DECT") Then GUICtrlSetData($idList, $aPorts[$i])   ; handsets first
	Next
	For $i = 0 To UBound($aPorts) - 1
		If Not StringInStr($aPorts[$i], "DECT") Then GUICtrlSetData($idList, $aPorts[$i])
	Next
	Local $idRing = GUICtrlCreateButton("Ring!", 10, 200, 165, 50)
	GUICtrlSetFont(-1, 14, 700)
	Local $idStop = GUICtrlCreateButton("Found it!", 185, 200, 165, 50)
	GUICtrlSetFont(-1, 14, 700)
	Local $idStatus = GUICtrlCreateLabel("", 10, 260, 340, 60)
	GUISetState(@SW_SHOW)
	While 1
		Switch GUIGetMsg()
			Case $GUI_EVENT_CLOSE
				ExitLoop
			Case $idRing
				Local $sPhone = GUICtrlRead($idList)
				If $sPhone = "" Then
					GUICtrlSetData($idStatus, "Please select a phone first.")
					ContinueLoop
				EndIf
				GUICtrlSetState($idRing, $GUI_DISABLE)
				RingPhone($sPhone, $idStatus, $idStop)
				GUICtrlSetState($idRing, $GUI_ENABLE)
		EndSwitch
	WEnd
	GUIDelete($hGUI)
EndFunc   ;==>ShowGUI
