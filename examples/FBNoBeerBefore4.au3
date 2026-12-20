#Region ;**** Directives created by AutoIt3Wrapper_GUI ****
#AutoIt3Wrapper_UseUpx=n
#AutoIt3Wrapper_Res_Fileversion=1.4.2.0
#AutoIt3Wrapper_Res_ProductVersion=1.4.2.0
#AutoIt3Wrapper_Res_Description=FixSomeBits FBNoBeerBefore4 - The FRITZ!Box easter egg "Kein Bier vor 4" as a desktop countdown
#AutoIt3Wrapper_Res_ProductName=FixSomeBits FBNoBeerBefore4
#AutoIt3Wrapper_Res_CompanyName=fixsomebits
#AutoIt3Wrapper_Res_LegalCopyright=(c) 2026 Markus Debus
#AutoIt3Wrapper_Res_Language=1033
#EndRegion ;**** Directives created by AutoIt3Wrapper_GUI ****
; Note on the version directives: always increase Res_ProductVersion together with Res_Fileversion.
; With #AutoIt3Wrapper_Res_Fileversion_AutoIncrement=y only the file version is increased automatically - the product version
; then falls behind and has to be updated by hand.

; SPDX-License-Identifier: GPL-3.0-or-later
; ===============================================================================================================================
; FBNoBeerBefore4 - tribute to one of the best known FRITZ!Box easter eggs.
;
; The easter egg .: Someone wrote in a forum that the FRITZ!Box can do everything except fetching beer. AVM answered with
;                   the dial code #96*6*: dialed on a phone connected to the box, the display shows "Kein Bier vor 4"
;                   ("no beer before 4") before 16:00 and "Bier holen" ("fetch beer") from 16:00. It originally appeared
;                   on ISDN phones with a display and still works today (tested with a FRITZ!Box 7690 and FRITZ!OS 8.25).
;                   Use the button "Try the easter egg" to see it on your box.
;
; What it does ...: - countdown window: "Kein Bier vor 4" until 16:00 (time of the FRITZ!Box, not of the PC), then
;                     "Bier holen!"
;                   - "Try the easter egg": dials #96*6* via the dialing aid. The selected phone rings; pick it up and
;                     watch its display.
;                   - optional at 16:00: a smart home lamp flashes and/or the easter egg phone rings
;                   - optional beer fridge service: a smart plug switches the fridge on in time, so the beer is cold at 4
;
; INI [NoBeerBefore4]
;   phone=DECT: Mobilteil 1   phone for the easter egg (empty = click-to-dial phone configured in the box)
;   ringat4=0                 1 = ring the phone at 16:00 with the easter egg
;   lampain=                  AIN of a lamp that flashes at 16:00 (empty = off)
;   fridgeain=                AIN of the plug of the beer fridge (empty = off)
;   fridgeon=14:30            time at which the fridge plug is switched on
;   beerhour=16               for night owls and other time zones ;-)
; Requirements ..: dialing aid enabled in the box ("Telephony > Calls > Dialing aid") and telephony rights; for lamp and
;                  fridge additionally the right "Smart Home".
; Remarks .......: Please enjoy responsibly. The script fetches no beer either.
; ===============================================================================================================================

#include <GUIConstantsEx.au3>
#include <StaticConstants.au3>
#include <TrayConstants.au3>
#include "_FBExampleCommon.au3"

Global Const $EGG_CODE = "#96*6*"
Global $g_sPhone = _Example_Setting("NoBeerBefore4", "phone", "")
Global $g_bRingAt4 = (_Example_Setting("NoBeerBefore4", "ringat4", "0") = "1")
Global $g_sLampAIN = _Example_Setting("NoBeerBefore4", "lampain", "")
Global $g_sFridgeAIN = _Example_Setting("NoBeerBefore4", "fridgeain", "")
Global $g_iFridgeOn = HHMM(_Example_Setting("NoBeerBefore4", "fridgeon", "14:30"))
Global $g_iBeerHour = Int(_Example_Setting("NoBeerBefore4", "beerhour", 16))
Global $g_iBoxOffset = 0      ; seconds the box clock is ahead of the PC clock
Global $g_sDoneDay = ""       ; day on which the 16:00 action has already run
Global $g_sFridgeDay = ""     ; day on which the fridge has already been switched on

If Not _Example_Open() Then Exit -1
SyncBoxTime()
Main()
_FSBFB_Close()

Func Main()
	Local $hGUI = GUICreate("Kein Bier vor 4", 520, 300)
	GUISetBkColor(0xFFF8E1)
	Local $idTitle = GUICtrlCreateLabel("", 10, 25, 500, 60, $SS_CENTER)
	GUICtrlSetFont(-1, 34, 800)
	Local $idSub = GUICtrlCreateLabel("", 10, 95, 500, 25, $SS_CENTER)
	GUICtrlSetFont(-1, 12, 400, 2)
	Local $idCount = GUICtrlCreateLabel("", 10, 130, 500, 50, $SS_CENTER)
	GUICtrlSetFont(-1, 28, 700, 0, "Consolas")
	Local $idInfo = GUICtrlCreateLabel("", 10, 185, 500, 40, $SS_CENTER)
	GUICtrlSetColor(-1, 0x707070)
	Local $idEgg = GUICtrlCreateButton("Try the easter egg (" & $EGG_CODE & ")", 60, 235, 260, 45)
	Local $idClose = GUICtrlCreateButton("Close", 340, 235, 120, 45)
	GUISetState(@SW_SHOW)

	Local $sLastState = "", $sLastCount = ""
	While 1
		Local $iNow = BoxSeconds()                       ; seconds since midnight (box time)
		Local $iLeft = $g_iBeerHour * 3600 - $iNow
		Local $sState = ($iLeft > 0) ? "wait" : "beer"
		If $sState <> $sLastState Then
			$sLastState = $sState
			If $sState = "wait" Then
				GUICtrlSetData($idTitle, "Kein Bier vor " & Mod($g_iBeerHour - 1, 12) + 1)
				GUICtrlSetData($idSub, "(no beer before " & $g_iBeerHour & ":00 - says your FRITZ!Box)")
				GUICtrlSetColor($idTitle, 0xB00000)
			Else
				GUICtrlSetData($idTitle, "Bier holen!")
				GUICtrlSetData($idSub, "(fetch beer - the FRITZ!Box officially allows it)")
				GUICtrlSetColor($idTitle, 0x1A7F37)
				GUICtrlSetData($idCount, "Prost!")
				BeerOClock()
			EndIf
		EndIf
		If $sState = "wait" Then
			Local $sCount = StringFormat("%d:%02d:%02d", Int($iLeft / 3600), Mod(Int($iLeft / 60), 60), Mod($iLeft, 60))
			If $sCount <> $sLastCount Then
				GUICtrlSetData($idCount, $sCount)
				$sLastCount = $sCount
			EndIf
		EndIf
		FridgeService($iNow)

		Switch GUIGetMsg()
			Case $GUI_EVENT_CLOSE, $idClose
				ExitLoop
			Case $idEgg
				GUICtrlSetData($idInfo, "Calling the phone ...")
				If RingEgg() Then
					GUICtrlSetData($idInfo, "Pick up the ringing phone and watch its display." & @CRLF & _
							"Nothing shown? Then your FRITZ!OS or phone no longer knows the easter egg.")
				Else
					GUICtrlSetData($idInfo, "Dialing failed: " & _FSBFB_GetLastError())
				EndIf
		EndSwitch
	WEnd
	GUIDelete($hGUI)
EndFunc   ;==>Main

; The box clock decides (it is NTP synchronized); falls back to the PC clock
Func SyncBoxTime()
	Local $sBox = _FSBFB_GetValue(_FSBFB_GetTimeInfo(), "NewCurrentLocalTime")   ; e.g. 2026-12-11T15:59:30+01:00
	Local $a = StringRegExp($sBox, "T(\d{2}):(\d{2}):(\d{2})", 1)
	If @error Then
		_FSBFB_Log("Box time not readable, using the PC clock")
		Return
	EndIf
	$g_iBoxOffset = ($a[0] * 3600 + $a[1] * 60 + $a[2]) - (@HOUR * 3600 + @MIN * 60 + @SEC)
	If Abs($g_iBoxOffset) > 43200 Then $g_iBoxOffset = 0   ; read around midnight - ignore
	_FSBFB_Log("Box time " & $a[0] & ":" & $a[1] & ":" & $a[2] & " (offset to the PC " & $g_iBoxOffset & " s)")
EndFunc   ;==>SyncBoxTime

Func BoxSeconds()
	Return Mod(@HOUR * 3600 + @MIN * 60 + @SEC + $g_iBoxOffset + 86400, 86400)
EndFunc   ;==>BoxSeconds

; Rings the easter egg phone: after pick-up the box dials #96*6* and the phone shows the message
Func RingEgg()
	Local $iRet = _FSBFB_Dial($EGG_CODE, $g_sPhone)
	_FSBFB_Log("Easter egg dialed (" & (($g_sPhone = "") ? "click-to-dial phone" : $g_sPhone) & "): " & ($iRet ? "OK" : _FSBFB_GetLastError()))
	Return $iRet
EndFunc   ;==>RingEgg

; Runs once per day at beer o'clock (also when the script is started after 16:00 - but then quietly)
Func BeerOClock()
	Local $sToday = @YEAR & @MON & @MDAY
	If $g_sDoneDay = $sToday Then Return
	Local $bLate = (BoxSeconds() > $g_iBeerHour * 3600 + 120)   ; started after 16:02: no fanfare
	$g_sDoneDay = $sToday
	If $bLate Then Return
	TrayTip("Bier holen!", "It is " & $g_iBeerHour & ":00 - the FRITZ!Box says: fetch beer.", 15, $TIP_ICONASTERISK)
	If $g_sLampAIN <> "" Then
		For $i = 1 To 4
			_FSBFB_AHA_SetSimpleOnOff($g_sLampAIN, 1)
			Sleep(500)
			_FSBFB_AHA_SetSimpleOnOff($g_sLampAIN, 0)
			Sleep(500)
		Next
	EndIf
	If $g_bRingAt4 Then RingEgg()
EndFunc   ;==>BeerOClock

; Switches the beer fridge on once per day at "fridgeon", so the beer is cold at 16:00
Func FridgeService($iNow)
	If $g_sFridgeAIN = "" Then Return
	Local $sToday = @YEAR & @MON & @MDAY
	If $g_sFridgeDay = $sToday Or $iNow < $g_iFridgeOn * 60 Or $iNow > $g_iBeerHour * 3600 Then Return
	$g_sFridgeDay = $sToday
	If _FSBFB_AHA_SetSwitch($g_sFridgeAIN, True) = 1 Then
		_FSBFB_Log("Beer fridge switched on")
		TrayTip("Beer fridge", "Switched on - the beer will be cold at " & $g_iBeerHour & ":00.", 10, $TIP_ICONASTERISK)
	Else
		_FSBFB_Log("Beer fridge could not be switched on: " & _FSBFB_GetLastError(), $FSBFB_LOG_ERROR)
	EndIf
EndFunc   ;==>FridgeService

Func HHMM($s)
	Local $a = StringSplit($s, ":")
	If $a[0] < 2 Then Return 0
	Return Int($a[1]) * 60 + Int($a[2])
EndFunc   ;==>HHMM
