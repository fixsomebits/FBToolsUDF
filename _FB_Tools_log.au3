#include-once
; SPDX-License-Identifier: GPL-3.0-or-later
; ===============================================================================================================================
; Title .........: _FB_Tools_log.au3 - log function of the compatibility layer
; Description ...: Provides _FB_Logfile(), which the old _FB_Tools_api.au3 got from "..\logfile\logfile.au3".
; Remarks .......: If your script additionally includes a file of your own that already defines _FB_Logfile()
;                  (e.g. the old logfile.au3), remove the line #include "_FB_Tools_log.au3" from _FB_Tools_api.au3,
;                  otherwise AutoIt reports "Duplicate function name".
; Author(s) .....: Markus Debus
; Copyright .....: (c) 2026 Markus Debus
; ===============================================================================================================================

; $level: 0 = always ... 3 = debug mode only. $sFile: different log file
Func _FB_Logfile($logtext, $level = 0, $sFile = Default)
	Local $iLevel = Eval("loglevel")
	If @error Then $iLevel = 3
	If $level > $iLevel Then Return
	Local $sLine = @MDAY & "." & @MON & "." & @YEAR & "-" & @HOUR & ":" & @MIN & ":" & @SEC & ": " & $logtext
	If Eval("logconsole") = 1 Then ConsoleWrite($sLine & @CRLF)
	If $sFile = Default Then $sFile = Eval("logfile")
	If $sFile = "" Then Return
	Local $hFile = FileOpen($sFile, 1 + 128) ; $FO_APPEND + $FO_UTF8
	If $hFile = -1 Then Return
	FileWriteLine($hFile, $sLine)
	FileClose($hFile)
EndFunc   ;==>_FB_Logfile
