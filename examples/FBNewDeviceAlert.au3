#Region ;**** Directives created by AutoIt3Wrapper_GUI ****
#AutoIt3Wrapper_UseUpx=n
#AutoIt3Wrapper_Res_Fileversion=1.4.2.0
#AutoIt3Wrapper_Res_ProductVersion=1.4.2.0
#AutoIt3Wrapper_Res_Description=FixSomeBits FBNewDeviceAlert - Report unknown devices in the FRITZ!Box home network
#AutoIt3Wrapper_Res_ProductName=FixSomeBits FBNewDeviceAlert
#AutoIt3Wrapper_Res_CompanyName=fixsomebits
#AutoIt3Wrapper_Res_LegalCopyright=(c) 2026 Markus Debus
#AutoIt3Wrapper_Res_Language=1033
#EndRegion ;**** Directives created by AutoIt3Wrapper_GUI ****
; Note on the version directives: always increase Res_ProductVersion together with Res_Fileversion.
; With #AutoIt3Wrapper_Res_Fileversion_AutoIncrement=y only the file version is increased automatically - the product version
; then falls behind and has to be updated by hand.

; SPDX-License-Identifier: GPL-3.0-or-later
; ===============================================================================================================================
; FBNewDeviceAlert - compares the home network devices of the box with a list of known devices and reports new ones.
;                      Meant to run regularly (e.g. every 15 minutes via the Windows task scheduler) - a small
;                      "who is in my network?" alarm for home and small offices.
;
; Usage .........: FBNewDeviceAlert.exe           check, report new devices (message box, closes after 5 minutes)
;                  FBNewDeviceAlert.exe /silent   check, only log (for scheduled tasks without a logged-on user)
;                  FBNewDeviceAlert.exe /learn    accept all current devices as known
; Known devices .: FBKnownDevices.ini next to the script, section [Known]: MAC=name / first seen
;                  (created automatically on the first run; entries can be edited or deleted by hand)
; Exit code .....: number of new devices, -1 = error
; Remarks .......: MAC addresses of smartphones are often randomized per network ("private address") - such a device
;                  appears once as new and is known from then on.
; ===============================================================================================================================

#include "_FBExampleCommon.au3"

Global Const $KNOWN_INI = @ScriptDir & "\FBKnownDevices.ini"

Global $g_bLearn = False, $g_bSilent = False
For $i = 1 To $CmdLine[0]
	If $CmdLine[$i] = "/learn" Then $g_bLearn = True
	If $CmdLine[$i] = "/silent" Then $g_bSilent = True
Next

If Not _Example_Open("Box", Not $g_bSilent) Then Exit -1
Exit Main()

Func Main()
	Local $aHosts = _FSBFB_Hosts_GetList()
	If @error Or Not IsArray($aHosts) Then
		_FSBFB_Log("Host list not readable: " & _FSBFB_GetLastError(), $FSBFB_LOG_ERROR)
		_FSBFB_Close()
		Return -1
	EndIf
	Local $iMAC = _Example_Col($aHosts, "MACAddress"), $iIP = _Example_Col($aHosts, "IPAddress")
	Local $iName = _Example_Col($aHosts, "HostName"), $iActive = _Example_Col($aHosts, "Active")
	Local $iIf = _Example_Col($aHosts, "InterfaceType")

	; first run: everything is known
	Local $bFirstRun = Not FileExists($KNOWN_INI)
	If $bFirstRun Then $g_bLearn = True

	Local $sNew = "", $iNew = 0
	For $i = 1 To UBound($aHosts) - 1
		Local $sMAC = StringUpper($aHosts[$i][$iMAC])
		If $sMAC = "" Then ContinueLoop
		If IniRead($KNOWN_INI, "Known", $sMAC, "") <> "" Then ContinueLoop
		Local $sInfo = $aHosts[$i][$iName] & " / " & $aHosts[$i][$iIP] & " / " & $sMAC & _
				(($iIf >= 0 And $aHosts[$i][$iIf] <> "") ? " / " & $aHosts[$i][$iIf] : "") & _
				(($aHosts[$i][$iActive] = "1") ? " (online)" : " (offline)")
		IniWrite($KNOWN_INI, "Known", $sMAC, _Example_SafeFileName($aHosts[$i][$iName]) & " / first seen " & @YEAR & "-" & @MON & "-" & @MDAY & " " & @HOUR & ":" & @MIN)
		If $g_bLearn Then ContinueLoop
		$iNew += 1
		$sNew &= "- " & $sInfo & @CRLF
		_FSBFB_Log("NEW DEVICE: " & $sInfo, $FSBFB_LOG_ERROR)
	Next
	_FSBFB_Close()

	If $g_bLearn Then
		_FSBFB_Log((UBound($aHosts) - 1) & " devices accepted as known")
		If Not $g_bSilent Then MsgBox(64, "FBNewDeviceAlert", (UBound($aHosts) - 1) & " devices accepted as known." & @CRLF & _
				"From now on new devices are reported." & @CRLF & @CRLF & "List: " & $KNOWN_INI, 60)
		Return 0
	EndIf
	If $iNew > 0 And Not $g_bSilent Then
		MsgBox(48 + 262144, "FBNewDeviceAlert", $iNew & " new device(s) in the home network:" & @CRLF & @CRLF & $sNew & @CRLF & _
				"They are now on the list of known devices. If you do not know a device: block it in the box" & @CRLF & _
				"(Home Network > Network) and change the WLAN password.", 300)
	EndIf
	If $iNew = 0 Then _FSBFB_Log("No new devices")
	Return $iNew
EndFunc   ;==>Main
