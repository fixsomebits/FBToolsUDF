#Region ;**** Directives created by AutoIt3Wrapper_GUI ****
#AutoIt3Wrapper_UseUpx=n
#AutoIt3Wrapper_Res_Fileversion=1.4.2.0
#AutoIt3Wrapper_Res_ProductVersion=1.4.2.0
#AutoIt3Wrapper_Res_Description=FixSomeBits FBConfigBackup - Back up settings and phonebooks of one or more FRITZ!Boxes
#AutoIt3Wrapper_Res_ProductName=FixSomeBits FBConfigBackup
#AutoIt3Wrapper_Res_CompanyName=fixsomebits
#AutoIt3Wrapper_Res_LegalCopyright=(c) 2026 Markus Debus
#AutoIt3Wrapper_Res_Language=1033
#EndRegion ;**** Directives created by AutoIt3Wrapper_GUI ****
; Note on the version directives: always increase Res_ProductVersion together with Res_Fileversion.
; With #AutoIt3Wrapper_Res_Fileversion_AutoIncrement=y only the file version is increased automatically - the product version
; then falls behind and has to be updated by hand.

; SPDX-License-Identifier: GPL-3.0-or-later
; ===============================================================================================================================
; FBConfigBackup - backs up the settings (like "System > Backup") and all phonebooks of every box in the INI.
;                    Meant as a nightly scheduled task, e.g. for all customer boxes of an IT service provider.
;
; Usage .........: FBConfigBackup.exe              all boxes (every INI section with a "host" key)
;                  FBConfigBackup.exe Box2         only this section
; INI [Backup] ..: folder=D:\Backup\FRITZ           target folder (default: Backup next to the script)
;                  keep=14                          number of backups kept per box (older ones are deleted)
;                  password=...                     password of the backup files (REQUIRED for restoring!)
;                  phonebooks=1                     additionally save all phonebooks as XML (0 = no)
; Result ........: <folder>\<section>\<section>_<YYYY-MM-DD_HHMM>.export (+ _phonebook<ID>.xml)
; Exit code .....: number of boxes that could not be backed up
; Remarks .......: With two-factor confirmation enabled, the box may demand a confirmation for the export - for automatic
;                  backups use a user for which no confirmation is required (see FRITZ!Box help "Two-factor").
;                  The export uses the web interface (firmwarecfg) and is therefore unofficial.
; ===============================================================================================================================

#include <File.au3>
#include "_FBExampleCommon.au3"

_FSBFB_SetLog($FSBFB_LOG_INFO, Not @Compiled, @ScriptDir & "\FBConfigBackup.log")
Global $g_sIni = _Example_IniPath()
If $g_sIni = "" Then
	_FSBFB_Log("No FBTools.ini found", $FSBFB_LOG_ERROR)
	Exit -1
EndIf

Global $g_sFolder = IniRead($g_sIni, "Backup", "folder", @ScriptDir & "\Backup")
Global $g_iKeep = Int(IniRead($g_sIni, "Backup", "keep", 14))
Global $g_sPassword = IniRead($g_sIni, "Backup", "password", "")
Global $g_bPhonebooks = (IniRead($g_sIni, "Backup", "phonebooks", "1") = "1")
If $g_sPassword = "" Then
	_FSBFB_Log("[Backup] password= is missing - without a password a backup cannot be restored", $FSBFB_LOG_ERROR)
	Exit -1
EndIf

Global $g_iFailed = 0
Global $g_aSections = IniReadSectionNames($g_sIni)
For $i = 1 To $g_aSections[0]
	If $CmdLine[0] >= 1 And $g_aSections[$i] <> $CmdLine[1] Then ContinueLoop
	If IniRead($g_sIni, $g_aSections[$i], "host", "") = "" And IniRead($g_sIni, $g_aSections[$i], "localfritzbox_ip_or_name", "") = "" Then ContinueLoop
	If Not BackupBox($g_aSections[$i]) Then $g_iFailed += 1
Next
_FSBFB_Log("Backup finished, " & $g_iFailed & " error(s)")
Exit $g_iFailed

Func BackupBox($sSection)
	Local $hBox = _FSBFB_OpenFromIni($g_sIni, $sSection)
	If @error Then
		_FSBFB_Log("[" & $sSection & "] " & _FSBFB_GetLastError(), $FSBFB_LOG_ERROR)
		Return False
	EndIf
	If Not _FSBFB_BoxReady() Then
		_FSBFB_Log("[" & $sSection & "] box not reachable", $FSBFB_LOG_ERROR)
		_FSBFB_Close($hBox)
		Return False
	EndIf
	Local $sDir = $g_sFolder & "\" & _Example_SafeFileName($sSection)
	Local $sStamp = @YEAR & "-" & @MON & "-" & @MDAY & "_" & @HOUR & @MIN
	Local $sBase = $sDir & "\" & _Example_SafeFileName($sSection) & "_" & $sStamp
	DirCreate($sDir)

	Local $bOK = _FSBFB_Web_ExportConfig($g_sPassword, $sBase & ".export")
	If $bOK Then
		_FSBFB_Log("[" & $sSection & "] settings saved: " & $sBase & ".export (" & FileGetSize($sBase & ".export") & " bytes)")
	Else
		_FSBFB_Log("[" & $sSection & "] settings NOT saved: " & _FSBFB_GetLastError(), $FSBFB_LOG_ERROR)
	EndIf

	If $g_bPhonebooks Then
		Local $aBooks = _FSBFB_Phonebook_List()
		For $b = 0 To UBound($aBooks) - 1
			Local $sFile = $sBase & "_phonebook" & $aBooks[$b][0] & ".xml"
			_FSBFB_Phonebook_Download($aBooks[$b][0], $sFile)
			If @error Then
				_FSBFB_Log("[" & $sSection & "] phonebook " & $aBooks[$b][0] & " NOT saved: " & _FSBFB_GetLastError(), $FSBFB_LOG_ERROR)
			Else
				_FSBFB_Log("[" & $sSection & "] phonebook " & $aBooks[$b][0] & " (" & $aBooks[$b][1] & ") saved")
			EndIf
		Next
	EndIf
	_FSBFB_Close($hBox)
	If $bOK Then Cleanup($sDir)
	Return $bOK
EndFunc   ;==>BackupBox

; Keeps the newest $g_iKeep backups (and their phonebooks) of a box, deletes older ones
Func Cleanup($sDir)
	If $g_iKeep < 1 Then Return
	Local $aFiles = _FileListToArray($sDir, "*.export", $FLTA_FILES)
	If @error Or $aFiles[0] <= $g_iKeep Then Return
	SortNames($aFiles)
	For $i = 1 To $aFiles[0] - $g_iKeep
		Local $sStem = StringTrimRight($aFiles[$i], 7)
		FileDelete($sDir & "\" & $aFiles[$i])
		FileDelete($sDir & "\" & $sStem & "_phonebook*.xml")
		_FSBFB_Log("old backup deleted: " & $aFiles[$i])
	Next
EndFunc   ;==>Cleanup

; Sorts the file names ascending (the time stamp in the name makes this chronological)
Func SortNames(ByRef $a)
	For $i = 1 To $a[0] - 1
		For $j = $i + 1 To $a[0]
			If StringCompare($a[$i], $a[$j]) > 0 Then
				Local $t = $a[$i]
				$a[$i] = $a[$j]
				$a[$j] = $t
			EndIf
		Next
	Next
EndFunc   ;==>SortNames
