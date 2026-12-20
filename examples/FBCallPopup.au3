#Region ;**** Directives created by AutoIt3Wrapper_GUI ****
#AutoIt3Wrapper_UseUpx=n
#AutoIt3Wrapper_Res_Fileversion=1.4.2.0
#AutoIt3Wrapper_Res_ProductVersion=1.4.2.0
#AutoIt3Wrapper_Res_Description=FixSomeBits FBCallPopup - Caller notification and call log via the FRITZ!Box call monitor
#AutoIt3Wrapper_Res_ProductName=FixSomeBits FBCallPopup
#AutoIt3Wrapper_Res_CompanyName=fixsomebits
#AutoIt3Wrapper_Res_LegalCopyright=(c) 2026 Markus Debus
#AutoIt3Wrapper_Res_Language=1033
#EndRegion ;**** Directives created by AutoIt3Wrapper_GUI ****
; Note on the version directives: always increase Res_ProductVersion together with Res_Fileversion.
; With #AutoIt3Wrapper_Res_Fileversion_AutoIncrement=y only the file version is increased automatically - the product version
; then falls behind and has to be updated by hand.

; SPDX-License-Identifier: GPL-3.0-or-later
; ===============================================================================================================================
; FBCallPopup - runs in the tray and shows incoming calls with the name from the FRITZ!Box phonebooks.
;                 Every call is written to a CSV file (FBCallPopup.csv). Optionally a smart home lamp flashes on RING -
;                 handy in the workshop, the garden or for people who hear the phone badly.
;
; INI [CallPopup] : country=49          own country code (to compare +49... with 0...)
;                   area=0271           own area code (completes numbers without area code), optional
;                   flashain=           AIN of a FRITZ!DECT lamp/plug that flashes on incoming calls (empty = off)
;                   flashcount=3        number of flashes
;                   csv=                path of the CSV file (default: FBCallPopup.csv next to the script)
; Requirements ..: call monitor enabled once with #96*5* (or _FSBFB_CallMonitor_Enable()), user with phonebook rights
;                  ("Voice messages, fax messages, FRITZ!App Fon and call list"), for flashing additionally "Smart Home".
; ===============================================================================================================================

#include <TrayConstants.au3>
#include "_FBExampleCommon.au3"

Opt("TrayMenuMode", 3)
Opt("TrayAutoPause", 0)

Global $g_sCountry = _Example_Setting("CallPopup", "country", "49")
Global $g_sArea = _Example_Setting("CallPopup", "area", "")
Global $g_sFlashAIN = _Example_Setting("CallPopup", "flashain", "")
Global $g_iFlashCount = Int(_Example_Setting("CallPopup", "flashcount", 3))
Global $g_sCsv = _Example_Setting("CallPopup", "csv", @ScriptDir & "\FBCallPopup.csv")
Global $g_oNames = ObjCreate("Scripting.Dictionary")     ; normalized number -> name
Global $g_oCalls = ObjCreate("Scripting.Dictionary")     ; connection ID -> "direction|number|name|connected"
Global $g_iSocket = -1, $g_hPhonebookTimer = 0

If Not _Example_Open() Then Exit -1
Main()

Func Main()
	Local $idExit = TrayCreateItem("Exit")
	TraySetToolTip("FixSomeBits FBCallPopup - starting ...")
	LoadPhonebooks()
	Local $hReconnect = 0
	While 1
		If TrayGetMsg() = $idExit Then ExitLoop
		; reload the phonebooks every hour (new contacts)
		If TimerDiff($g_hPhonebookTimer) > 3600000 Then LoadPhonebooks()
		; (re)connect to the call monitor
		If $g_iSocket <= 0 Then
			If $hReconnect = 0 Or TimerDiff($hReconnect) > 30000 Then
				$hReconnect = TimerInit()
				$g_iSocket = _FSBFB_CallMonitor_Open()
				TraySetToolTip("FixSomeBits FBCallPopup - " & (($g_iSocket > 0) ? "waiting for calls" : "no connection to the call monitor (#96*5*?)"))
			EndIf
			Sleep(100)
			ContinueLoop
		EndIf
		Local $aEvents = _FSBFB_CallMonitor_Read($g_iSocket)
		If @error Then
			_FSBFB_Log("Call monitor connection lost, reconnecting", $FSBFB_LOG_ERROR)
			_FSBFB_CallMonitor_Close($g_iSocket)
			$g_iSocket = -1
			ContinueLoop
		EndIf
		For $i = 0 To UBound($aEvents) - 1
			HandleEvent($aEvents, $i)
		Next
		Sleep(100)
	WEnd
	If $g_iSocket > 0 Then _FSBFB_CallMonitor_Close($g_iSocket)
	_FSBFB_Close()
EndFunc   ;==>Main

; Reads all phonebooks of the box into the dictionary number -> name
Func LoadPhonebooks()
	$g_hPhonebookTimer = TimerInit()
	Local $aBooks = _FSBFB_Phonebook_List()
	If @error Then Return _FSBFB_Log("Phonebooks not readable: " & _FSBFB_GetLastError(), $FSBFB_LOG_ERROR)
	$g_oNames.RemoveAll()
	For $b = 0 To UBound($aBooks) - 1
		Local $aEntries = _FSBFB_Phonebook_GetEntries($aBooks[$b][0])
		If @error Then ContinueLoop
		For $i = 1 To UBound($aEntries) - 1
			Local $sNum = _Example_NormNumber($aEntries[$i][2], $g_sCountry, $g_sArea)
			If $sNum <> "" And Not $g_oNames.Exists($sNum) Then $g_oNames.Item($sNum) = $aEntries[$i][1]
		Next
	Next
	_FSBFB_Log($g_oNames.Count & " phone numbers loaded from " & UBound($aBooks) & " phonebook(s)")
EndFunc   ;==>LoadPhonebooks

Func LookupName($sNumber)
	If $sNumber = "" Then Return "(number withheld)"
	Local $sNorm = _Example_NormNumber($sNumber, $g_sCountry, $g_sArea)
	If $g_oNames.Exists($sNorm) Then Return $g_oNames.Item($sNorm)
	Return ""
EndFunc   ;==>LookupName

; One line of the call monitor: [0] date, [1] type, [2] connection ID, [3..] depending on the type
Func HandleEvent(ByRef $aEv, $i)
	Local $sID = $aEv[$i][2]
	Switch $aEv[$i][1]
		Case "RING"     ; [3] caller, [4] own number, [5] line
			Local $sName = LookupName($aEv[$i][3])
			$g_oCalls.Item($sID) = "in|" & $aEv[$i][3] & "|" & $sName & "|0"
			Local $sWho = ($sName <> "") ? $sName & @CRLF & $aEv[$i][3] : (($aEv[$i][3] = "") ? "(number withheld)" : $aEv[$i][3])
			TrayTip("Incoming call", $sWho & @CRLF & "to " & $aEv[$i][4], 20, $TIP_ICONASTERISK)
			_FSBFB_Log("RING " & $aEv[$i][3] & " " & $sName & " -> " & $aEv[$i][4])
			Flash()
		Case "CALL"     ; [3] extension, [4] own number, [5] destination
			$g_oCalls.Item($sID) = "out|" & $aEv[$i][5] & "|" & LookupName($aEv[$i][5]) & "|0"
		Case "CONNECT"
			If $g_oCalls.Exists($sID) Then $g_oCalls.Item($sID) = StringTrimRight($g_oCalls.Item($sID), 1) & "1"
		Case "DISCONNECT"   ; [3] duration in seconds
			If Not $g_oCalls.Exists($sID) Then Return
			Local $a = StringSplit($g_oCalls.Item($sID), "|", 2)
			$g_oCalls.Remove($sID)
			Local $sResult = ($a[3] = "1") ? "answered" : (($a[0] = "in") ? "missed" : "not reached")
			WriteCsv($aEv[$i][0], $a[0], $a[1], $a[2], $sResult, $aEv[$i][3])
			If $a[0] = "in" And $a[3] <> "1" Then TrayTip("Missed call", (($a[2] <> "") ? $a[2] & " " : "") & $a[1], 20, $TIP_ICONEXCLAMATION)
	EndSwitch
EndFunc   ;==>HandleEvent

Func WriteCsv($sDate, $sDir, $sNumber, $sName, $sResult, $iSeconds)
	Local $bNew = Not FileExists($g_sCsv)
	Local $hFile = FileOpen($g_sCsv, 1 + 128) ; append, UTF-8 with BOM (Excel)
	If $hFile = -1 Then Return _FSBFB_Log("CSV not writable: " & $g_sCsv, $FSBFB_LOG_ERROR)
	If $bNew Then FileWriteLine($hFile, "Date;Direction;Number;Name;Result;Seconds")
	FileWriteLine($hFile, $sDate & ";" & $sDir & ";" & $sNumber & ";" & StringReplace($sName, ";", ",") & ";" & $sResult & ";" & Int($iSeconds))
	FileClose($hFile)
EndFunc   ;==>WriteCsv

; Lamp/plug flashes $g_iFlashCount times and is then switched back to its previous state
Func Flash()
	If $g_sFlashAIN = "" Then Return
	Local $iBefore = _FSBFB_AHA_GetSwitchState($g_sFlashAIN)   ; -1 = unknown / no plug (e.g. a lamp)
	For $n = 1 To $g_iFlashCount
		_FSBFB_AHA_SetSimpleOnOff($g_sFlashAIN, 1)
		Sleep(700)
		_FSBFB_AHA_SetSimpleOnOff($g_sFlashAIN, 0)
		Sleep(700)
	Next
	If $iBefore = 1 Then _FSBFB_AHA_SetSimpleOnOff($g_sFlashAIN, 1)
EndFunc   ;==>Flash
