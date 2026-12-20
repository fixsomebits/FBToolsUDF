#Region ;**** Directives created by AutoIt3Wrapper_GUI ****
#AutoIt3Wrapper_UseUpx=n
#AutoIt3Wrapper_Res_Fileversion=1.4.2.0
#AutoIt3Wrapper_Res_ProductVersion=1.4.2.0
#AutoIt3Wrapper_Res_Description=FixSomeBits FBTAMArchive - Archive new FRITZ!Box voice messages as audio files
#AutoIt3Wrapper_Res_ProductName=FixSomeBits FBTAMArchive
#AutoIt3Wrapper_Res_CompanyName=fixsomebits
#AutoIt3Wrapper_Res_LegalCopyright=(c) 2026 Markus Debus
#AutoIt3Wrapper_Res_Language=1033
#EndRegion ;**** Directives created by AutoIt3Wrapper_GUI ****
; Note on the version directives: always increase Res_ProductVersion together with Res_Fileversion.
; With #AutoIt3Wrapper_Res_Fileversion_AutoIncrement=y only the file version is increased automatically - the product version
; then falls behind and has to be updated by hand.

; SPDX-License-Identifier: GPL-3.0-or-later
; ===============================================================================================================================
; FBTAMArchive - saves new messages of all answering machines as audio files with a meaningful name, e.g.
;                  "2026-12-03_1602_0271999_Müller, Hans.wav", and lists them in index.csv. Useful to keep messages longer
;                  than the box does, to put them on a shared drive for the office or to forward them with another script.
;
; Usage .........: FBTAMArchive.exe            archive new messages and mark them as read in the box
;                  FBTAMArchive.exe /all       archive all messages (already archived files are skipped)
;                  FBTAMArchive.exe /keepnew   do not mark them as read (the box keeps signaling new messages)
; INI [TAMArchive] folder=D:\Voice messages   target folder (default: TAM next to the script)
; Exit code .....: number of archived messages, -1 = error
; Requirements ..: user with the right "Voice messages, fax messages, FRITZ!App Fon and call list".
; ===============================================================================================================================

#include "_FBExampleCommon.au3"

Global $g_bAll = False, $g_bKeepNew = False
For $i = 1 To $CmdLine[0]
	If $CmdLine[$i] = "/all" Then $g_bAll = True
	If $CmdLine[$i] = "/keepnew" Then $g_bKeepNew = True
Next

If Not _Example_Open("Box", False) Then Exit -1
Global $g_sFolder = _Example_Setting("TAMArchive", "folder", @ScriptDir & "\TAM")
Exit Main()

Func Main()
	Local $aTAMs = _FSBFB_TAM_GetList()
	If @error Then
		_FSBFB_Log("Answering machines not readable: " & _FSBFB_GetLastError(), $FSBFB_LOG_ERROR)
		_FSBFB_Close()
		Return -1
	EndIf
	Local $iCount = 0
	For $t = 1 To UBound($aTAMs) - 1
		If $aTAMs[$t][1] <> "1" Then ContinueLoop ; not set up (Display = 0)
		Local $iTAM = Int($aTAMs[$t][0])
		Local $aMsg = _FSBFB_TAM_GetMessages($iTAM)
		If @error Then
			_FSBFB_Log("TAM " & $iTAM & ": messages not readable: " & _FSBFB_GetLastError(), $FSBFB_LOG_ERROR)
			ContinueLoop
		EndIf
		Local $cIdx = _Example_Col($aMsg, "Index"), $cDate = _Example_Col($aMsg, "Date"), $cNum = _Example_Col($aMsg, "Number")
		Local $cName = _Example_Col($aMsg, "Name"), $cNew = _Example_Col($aMsg, "New"), $cPath = _Example_Col($aMsg, "Path")
		Local $cDur = _Example_Col($aMsg, "Duration")
		For $m = 1 To UBound($aMsg) - 1
			If Not $g_bAll And $aMsg[$m][$cNew] <> "1" Then ContinueLoop
			Local $sTAMName = ($aTAMs[$t][3] <> "") ? $aTAMs[$t][3] : "TAM" & $iTAM
			Local $sFile = $g_sFolder & "\" & _Example_SafeFileName($sTAMName) & "\" & _Example_BoxDateToSortable($aMsg[$m][$cDate]) & "_" & _
					_Example_SafeFileName(($aMsg[$m][$cNum] <> "") ? $aMsg[$m][$cNum] : "unknown") & _
					(($aMsg[$m][$cName] <> "") ? "_" & _Example_SafeFileName($aMsg[$m][$cName]) : "") & ".wav"
			If FileExists($sFile) Then ContinueLoop
			If Not _FSBFB_TAM_DownloadMessage($aMsg[$m][$cPath], $sFile) Then
				_FSBFB_Log("Message " & $aMsg[$m][$cIdx] & " not loaded: " & _FSBFB_GetLastError(), $FSBFB_LOG_ERROR)
				ContinueLoop
			EndIf
			$iCount += 1
			_FSBFB_Log("saved: " & $sFile)
			WriteIndex($sTAMName, $aMsg[$m][$cDate], $aMsg[$m][$cNum], $aMsg[$m][$cName], $aMsg[$m][$cDur], $sFile)
			If Not $g_bKeepNew And $aMsg[$m][$cNew] = "1" Then _FSBFB_TAM_MarkMessage($iTAM, $aMsg[$m][$cIdx], True)
		Next
	Next
	_FSBFB_Close()
	_FSBFB_Log($iCount & " message(s) archived")
	Return $iCount
EndFunc   ;==>Main

Func WriteIndex($sTAM, $sDate, $sNumber, $sName, $sDuration, $sFile)
	Local $sIndex = $g_sFolder & "\index.csv"
	Local $bNew = Not FileExists($sIndex)
	Local $hFile = FileOpen($sIndex, 1 + 8 + 128) ; append, create folder, UTF-8 with BOM
	If $hFile = -1 Then Return
	If $bNew Then FileWriteLine($hFile, "Answering machine;Date;Number;Name;Duration;File")
	FileWriteLine($hFile, $sTAM & ";" & $sDate & ";" & $sNumber & ";" & StringReplace($sName, ";", ",") & ";" & $sDuration & ";" & $sFile)
	FileClose($hFile)
EndFunc   ;==>WriteIndex
