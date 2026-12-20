#Region ;**** Directives created by AutoIt3Wrapper_GUI ****
#AutoIt3Wrapper_UseUpx=n
#AutoIt3Wrapper_Res_Fileversion=1.4.2.0
#AutoIt3Wrapper_Res_ProductVersion=1.4.2.0
#AutoIt3Wrapper_Res_Description=FixSomeBits FBMorseLamp - Blink a text in Morse code with a FRITZ! smart home lamp
#AutoIt3Wrapper_Res_ProductName=FixSomeBits FBMorseLamp
#AutoIt3Wrapper_Res_CompanyName=fixsomebits
#AutoIt3Wrapper_Res_LegalCopyright=(c) 2026 Markus Debus
#AutoIt3Wrapper_Res_Language=1033
#EndRegion ;**** Directives created by AutoIt3Wrapper_GUI ****
; Note on the version directives: always increase Res_ProductVersion together with Res_Fileversion.
; With #AutoIt3Wrapper_Res_Fileversion_AutoIncrement=y only the file version is increased automatically - the product version
; then falls behind and has to be updated by hand.

; SPDX-License-Identifier: GPL-3.0-or-later
; ===============================================================================================================================
; FBMorseLamp - just for fun: a FRITZ!DECT lamp (e.g. FRITZ!DECT 500) blinks a text in Morse code.
;                 "Dinner is ready" for the kids' room, "SOS" when the coffee has run out, or "CQ" for radio amateurs.
;
; Usage .........: FBMorseLamp.exe <AIN> [text] [unit ms]
;                  e.g.  FBMorseLamp.exe "13077 0012345-1" "DINNER" 400
;                  without parameters: AIN, text and unit from INI [MorseLamp] ain=, text=SOS, unit=500
; Remarks .......: - Every on/off is an HTTP request to the box, so units below ~300 ms are not reliable.
;                  - Better use a lamp than a plug: plugs switch a relay and wear out (and click loudly).
;                  - The previous state of the lamp is restored at the end.
;                  - The AIN is shown in the box under Smart Home > Devices and Groups (device details) or by
;                    _FSBFB_AHA_GetDeviceList().
; Requirements ..: user with the right "Smart Home".
; ===============================================================================================================================

#include "_FBExampleCommon.au3"

Global $g_sAIN = _Example_Setting("MorseLamp", "ain", "")
Global $g_sText = _Example_Setting("MorseLamp", "text", "SOS")
Global $g_iUnit = Int(_Example_Setting("MorseLamp", "unit", 500))
If $CmdLine[0] >= 1 Then $g_sAIN = $CmdLine[1]
If $CmdLine[0] >= 2 Then $g_sText = $CmdLine[2]
If $CmdLine[0] >= 3 Then $g_iUnit = Int($CmdLine[3])
If $g_iUnit < 200 Then $g_iUnit = 200
If $g_sAIN = "" Then
	MsgBox(64, "FBMorseLamp", "Usage: FBMorseLamp.exe <AIN> [text] [unit ms]", 30)
	Exit 1
EndIf

If Not _Example_Open() Then Exit -1

Global $g_oMorse = ObjCreate("Scripting.Dictionary")
InitMorse()

; current state (<simpleonoff><state> or <switch><state>), restored at the end
Global $g_iBefore = 0
Global $g_aState = StringRegExp(_FSBFB_AHA_GetDeviceInfos($g_sAIN), "<state>([01])</state>", 1)
If Not @error Then $g_iBefore = Int($g_aState[0])

_FSBFB_Log("Blinking '" & $g_sText & "' on " & $g_sAIN & " (" & $g_iUnit & " ms)")
Global $g_iExit = 0
If Not Lamp(0) Then
	MsgBox(48, "FBMorseLamp", "Lamp does not respond: " & _FSBFB_GetLastError(), 30)
	$g_iExit = 1
Else
	Sleep(3 * $g_iUnit)
	Blink(StringUpper($g_sText))
	Sleep(3 * $g_iUnit)
	Lamp($g_iBefore)
EndIf
_FSBFB_Close()
Exit $g_iExit

; Dot = 1 unit on, dash = 3 units on, gap between signs = 1 unit, between letters = 3, between words = 7
Func Blink($sText)
	For $i = 1 To StringLen($sText)
		Local $c = StringMid($sText, $i, 1)
		If $c = " " Then
			Sleep(4 * $g_iUnit) ; 3 units after the letter + 4 = 7
			ContinueLoop
		EndIf
		If Not $g_oMorse.Exists($c) Then ContinueLoop
		Local $sCode = $g_oMorse.Item($c)
		ConsoleWrite($c & "  " & $sCode & @CRLF)
		For $j = 1 To StringLen($sCode)
			Pulse((StringMid($sCode, $j, 1) = "-") ? 3 : 1)
			If $j < StringLen($sCode) Then Pause(1)
		Next
		Pause(3)
	Next
EndFunc   ;==>Blink

; Switches on for n units. The time of the HTTP request is deducted so the rhythm stays even.
Func Pulse($iUnits)
	Local $t = TimerInit()
	Lamp(1)
	Wait($t, $iUnits)
	Lamp(0)
EndFunc   ;==>Pulse

Func Pause($iUnits)
	Sleep($iUnits * $g_iUnit)
EndFunc   ;==>Pause

Func Wait($hTimer, $iUnits)
	Local $iRest = $iUnits * $g_iUnit - TimerDiff($hTimer)
	If $iRest > 0 Then Sleep($iRest)
EndFunc   ;==>Wait

Func Lamp($iOn)
	Return _FSBFB_AHA_SetSimpleOnOff($g_sAIN, $iOn)
EndFunc   ;==>Lamp

Func InitMorse()
	Local $a = StringSplit("A.-|B-...|C-.-.|D-..|E.|F..-.|G--.|H....|I..|J.---|K-.-|L.-..|M--|N-.|O---|P.--.|Q--.-|R.-.|S...|T-|" & _
			"U..-|V...-|W.--|X-..-|Y-.--|Z--..|0-----|1.----|2..---|3...--|4....-|5.....|6-....|7--...|8---..|9----.|" & _
			"..-.-.-|,--..--|?..--..|!-.-.--|/-..-.|=-...-|+.-.-.|@.--.-.|Ä.-.-|Ö---.|Ü..--", "|", 2)
	For $i = 0 To UBound($a) - 1
		$g_oMorse.Item(StringLeft($a[$i], 1)) = StringTrimLeft($a[$i], 1)
	Next
EndFunc   ;==>InitMorse
