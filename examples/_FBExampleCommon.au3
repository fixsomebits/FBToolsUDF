#include-once
; SPDX-License-Identifier: GPL-3.0-or-later
; ===============================================================================================================================
; Title .........: _FBExampleCommon.au3 - small helpers shared by the example scripts of FBToolsUDF
; Author ........: Markus Debus
; Remarks .......: Every example opens the box with _Example_Open(), which looks for the configuration in this order:
;                  1. <ScriptName>.ini next to the script (e.g. FBGuestWLANTimer.ini)
;                  2. FBTools.ini next to the script
;                  3. FBTools.ini in the parent folder (project folder)
;                  Example-specific settings are read from the same INI (see the head of each example and README.md).
; ===============================================================================================================================

#include "..\FBToolsUDF.au3"

Global $g_sExampleIni = ""

; Returns the path of the INI used by the examples ("" if none exists)
Func _Example_IniPath()
	If $g_sExampleIni <> "" Then Return $g_sExampleIni
	Local $aTry[3] = [@ScriptDir & "\" & StringRegExpReplace(@ScriptName, "\.[^.]+$", "") & ".ini", _
			@ScriptDir & "\FBTools.ini", @ScriptDir & "\..\FBTools.ini"]
	For $i = 0 To UBound($aTry) - 1
		If FileExists($aTry[$i]) Then
			$g_sExampleIni = $aTry[$i]
			ExitLoop
		EndIf
	Next
	Return $g_sExampleIni
EndFunc   ;==>_Example_IniPath

; Opens the box of the INI section $sSection. Log: <ScriptName>.log next to the script (level INFO, [Log] of the INI overrides).
; Returns the session handle; on failure 0 (and a message box if $bShowError = True)
Func _Example_Open($sSection = "Box", $bShowError = True)
	_FSBFB_SetLog($FSBFB_LOG_INFO, Not @Compiled, @ScriptDir & "\" & StringRegExpReplace(@ScriptName, "\.[^.]+$", "") & ".log")
	Local $sIni = _Example_IniPath()
	If $sIni = "" Then
		_FSBFB_Log("No FBTools.ini found (see FBTools.ini.example)", $FSBFB_LOG_ERROR)
		If $bShowError Then MsgBox(48, @ScriptName, "No FBTools.ini found." & @CRLF & "Copy FBTools.ini.example to FBTools.ini and adjust it.", 30)
		Return 0
	EndIf
	Local $hBox = _FSBFB_OpenFromIni($sIni, $sSection)
	If @error Then
		If $bShowError Then MsgBox(48, @ScriptName, "FRITZ!Box: " & _FSBFB_GetLastError(), 30)
		Return 0
	EndIf
	Return $hBox
EndFunc   ;==>_Example_Open

; Reads an example setting from the INI (section = name of the example, e.g. [GuestWLANTimer])
Func _Example_Setting($sSection, $sKey, $sDefault = "")
	Local $sIni = _Example_IniPath()
	If $sIni = "" Then Return $sDefault
	Return IniRead($sIni, $sSection, $sKey, $sDefault)
EndFunc   ;==>_Example_Setting

; Column index of $sName in row 0 of a table returned by the UDF (-1 if not present)
Func _Example_Col(ByRef $aTable, $sName)
	If Not IsArray($aTable) Or UBound($aTable, 0) <> 2 Then Return -1
	For $j = 0 To UBound($aTable, 2) - 1
		If $aTable[0][$j] = $sName Then Return $j
	Next
	Return -1
EndFunc   ;==>_Example_Col

; Phone number reduced to digits for comparisons: "+49 271 999" -> "0271999", "0271/999" -> "0271999"
; $sCountry = own country code (without +/00), $sArea = own area code (with leading 0) to complete local numbers
Func _Example_NormNumber($sNumber, $sCountry = "49", $sArea = "")
	Local $s = StringRegExpReplace($sNumber, "[^0-9+]", "")
	If StringLeft($s, 1) = "+" Then $s = "00" & StringTrimLeft($s, 1)
	If StringLeft($s, 2 + StringLen($sCountry)) = "00" & $sCountry Then $s = "0" & StringTrimLeft($s, 2 + StringLen($sCountry))
	If $sArea <> "" And StringLen($s) > 2 And StringLeft($s, 1) <> "0" Then $s = $sArea & $s
	Return $s
EndFunc   ;==>_Example_NormNumber

; File name without characters that Windows does not allow
Func _Example_SafeFileName($sName)
	Return StringStripWS(StringRegExpReplace($sName, '[\\/:*?"<>|\x00-\x1F]', "_"), 3)
EndFunc   ;==>_Example_SafeFileName

; FRITZ!Box date "03.12.26 16:02" -> "2026-12-03_1602" (for file names and sorting)
Func _Example_BoxDateToSortable($sDate)
	Local $a = StringRegExp($sDate, "(\d{1,2})\.(\d{1,2})\.(\d{2,4})\D+(\d{1,2}):(\d{2})", 1)
	If @error Then Return _Example_SafeFileName($sDate)
	Local $sYear = (StringLen($a[2]) = 2) ? "20" & $a[2] : $a[2]
	Return $sYear & "-" & StringFormat("%02d-%02d_%02d%s", $a[1], $a[0], $a[3], $a[4])
EndFunc   ;==>_Example_BoxDateToSortable
