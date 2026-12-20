#include-once
; SPDX-License-Identifier: GPL-3.0-or-later
; ===============================================================================================================================
; Title .........: _FB_Tools_api.au3 - compatibility layer for FBToolsUDF
; Description ...: Provides the functions and global variables of the old _FB_Tools_api.au3 (v1.650) and
;                  redirects them to FBToolsUDF. Existing scripts keep working, but use the new login
;                  (PBKDF2), TR-064 etc.
; Author(s) .....: Markus Debus
; Remarks .......: Interface and parts of the helper functions from _FB_Tools 1.650
; Copyright .....: (c) 2012-2026 Markus Debus
; Remarks .......: New scripts should use the _FSBFB_* functions from FBToolsUDF.au3 directly.
;                  The old WinHttp.au3 UDF is no longer needed. $hOpen/$hConnect only exist as placeholders.
; ===============================================================================================================================

#include <Array.au3>
#include <WinAPI.au3>
#include <File.au3>
#include <Crypt.au3>
#include "FBToolsUDF.au3"
#include "_FB_Tools_log.au3"

; Global variables of the old UDF (partly used directly by old scripts, e.g. $fritzbox_ip_or_name, $sDisp)
Global $fbtapiversion = "1.650-compat (FBToolsUDF " & $FSBFB_VERSION & ")"
Global $logfile = @ScriptDir & "\_FB_Tools.log"
Global $logconsole = 0
Global $loglevel = 3
Global $logdelete = 1
Global $sid = "0000000000000000"
Global $port = 80
Global $fritzbox_ip_or_name = "fritz.box"
Global $hOpen = 0, $hConnect = 0
Global $username = "", $password = ""
Global $enable_remote_config = 0, $check_cert = 1
Global $local_config_port = 80
Global $remote_config_user = "", $remote_config_password = "", $remote_config_port = 443
Global $sDisp = ""
Global $__g_iFBCompat_Session = 0

;=============================================================================================================
; Description ...: Reads the settings from the INI (old keys, sections [Box] and [Log]) and creates a
;                  FBToolsUDF session.
; Return values .: 1 = OK, 0 = box not reachable / configuration error
;=============================================================================================================
Func _FB_Init($inifile = Default)
	If $inifile = Default Then $inifile = @ScriptDir & "\_FB_Tools.ini"

	$username = IniRead($inifile, "Box", "username", "")
	$password = IniRead($inifile, "Box", "password", "")
	$enable_remote_config = Int(IniRead($inifile, "Box", "enable_remote_config", 0))
	$check_cert = Int(IniRead($inifile, "Box", "check_cert", 1))
	Local $sLocal = IniRead($inifile, "Box", "localfritzbox_ip_or_name", "fritz.box")
	$local_config_port = Int(IniRead($inifile, "Box", "local_config_port", 80))
	Local $sRemote = IniRead($inifile, "Box", "remotefritzbox_ip_or_name", "fritz.box")
	$remote_config_user = IniRead($inifile, "Box", "remote_config_user", "")
	$remote_config_password = IniRead($inifile, "Box", "remote_config_password", "")
	$remote_config_port = Int(IniRead($inifile, "Box", "remote_config_port", 443))

	$logfile = IniRead($inifile, "Log", "logfile", @ScriptDir & "\_FB_Tools.log")
	$logconsole = Int(IniRead($inifile, "Log", "logconsole", 0))
	$loglevel = Int(IniRead($inifile, "Log", "loglevel", 3))
	$logdelete = Int(IniRead($inifile, "Log", "logdelete", 1))
	If $logdelete = 1 And $logfile <> "" Then FileDelete($logfile)
	; route the log of the new UDF to the same log file
	_FSBFB_SetLog($loglevel >= 3 ? $FSBFB_LOG_VERBOSE : $loglevel, ($logconsole = 1), $logfile)

	If $__g_iFBCompat_Session > 0 Then _FSBFB_Close($__g_iFBCompat_Session)
	If $enable_remote_config = 1 Then
		If $remote_config_user = "" Or $remote_config_password = "" Or $remote_config_port = 0 Then
			_FB_Logfile("_FB_Init: Error: Remote config mode enabled, but no username or no password or no port provided")
			Return 0
		EndIf
		$fritzbox_ip_or_name = $sRemote
		$port = $remote_config_port
		$__g_iFBCompat_Session = _FSBFB_Open($sRemote, $remote_config_user, $remote_config_password, True, $remote_config_port)
	Else
		$fritzbox_ip_or_name = $sLocal
		$port = $local_config_port
		$__g_iFBCompat_Session = _FSBFB_Open($sLocal, $username, $password, False, $local_config_port)
	EndIf
	If $__g_iFBCompat_Session = 0 Then Return 0
	_FSBFB_SetOption("IgnoreCertErrors", ($check_cert = 0))
	If $enable_remote_config = 1 And $check_cert = 1 Then _FB_Logfile("_FB_Init: Note: certificate check active - the self-signed box certificate must be trusted in the Windows certificate store", 3)

	If _FB_BoxReady() Then
		$hOpen = 1
		$hConnect = 1
		Return 1
	EndIf
	_FB_Logfile("_FB_Init: Error: FritzBox not found at " & $fritzbox_ip_or_name)
	Return 0
EndFunc   ;==>_FB_Init

Func __FBCompat_Select()
	If $__g_iFBCompat_Session > 0 Then _FSBFB_Select($__g_iFBCompat_Session)
EndFunc   ;==>__FBCompat_Select

Func _FB_BoxReady($waittime = 4000)
	__FBCompat_Select()
	Local $iRet = _FSBFB_BoxReady($waittime)
	Return ($iRet = 1) ? 1 : 0
EndFunc   ;==>_FB_BoxReady

Func _FB_GetStatus()
	__FBCompat_Select()
	Return _FSBFB_GetSystemStatus(True)
EndFunc   ;==>_FB_GetStatus

Func _FB_GetStatusXML()
	__FBCompat_Select()
	Return _FSBFB_GetBoxInfoXML(True)
EndFunc   ;==>_FB_GetStatusXML

Func _FB_GetFWVersion()
	__FBCompat_Select()
	Local $a = _FSBFB_GetSystemStatus()
	If @error Then Return ""
	Return StringRight(_FSBFB_GetValue($a, "Firmware"), 4)
EndFunc   ;==>_FB_GetFWVersion

Func _FB_FBModel()
	__FBCompat_Select()
	Local $a = _FSBFB_GetSystemStatus()
	If @error Then Return ""
	Return _FSBFB_GetValue($a, "Model")
EndFunc   ;==>_FB_FBModel

Func _FB_FBAnnex()
	__FBCompat_Select()
	Local $a = _FSBFB_GetSystemStatus()
	If @error Then Return ""
	Return _FSBFB_GetValue($a, "Annex")
EndFunc   ;==>_FB_FBAnnex

; Old request functions: as before, fields are NOT encoded and the SID must be in $fields yourself
Func _FB_PostForm($page, $fields)
	_FB_Logfile("_FB_PostForm: Start", 3)
	Return _FB_Request($page, $fields, "POST")
EndFunc   ;==>_FB_PostForm

Func _FB_GetRequest($page, $fields)
	_FB_Logfile("Executing GetRequest", 3)
	Return _FB_Request($page, $fields, "GET")
EndFunc   ;==>_FB_GetRequest

Func _FB_Request($page, $fields, $mode = "GET")
	__FBCompat_Select()
	$mode = StringUpper($mode)
	If $mode <> "POST" And $mode <> "GET" Then
		_FB_Logfile("_FB_Request: Error: called with wrong mode parameter: " & $mode)
		Return SetError(1, 0, "")
	EndIf
	Local $sResult = _FSBFB_WebRequest($page, $fields, $mode, False, False)
	Local $iErr = @error
	$sDisp = __FSBFB_GetHeader("Content-Disposition")
	If $iErr Or $sResult = "" Then
		_FB_Logfile("_FB_Request: Error: request failed (" & _FSBFB_GetLastError() & ")")
		Return SetError(1, 0, "")
	EndIf
	Return $sResult
EndFunc   ;==>_FB_Request

Func _FB_CalculateResponse($challenge)
	Return _FSBFB_CalcResponseMD5($challenge, ($enable_remote_config = 1) ? $remote_config_password : $password)
EndFunc   ;==>_FB_CalculateResponse

Func _FB_makeDots($string)
	Return StringRegExpReplace($string, "[^ \x0-\xFF]", ".")
EndFunc   ;==>_FB_makeDots

Func _FB_GetSID()
	__FBCompat_Select()
	$sid = _FSBFB_GetSID()
	Return $sid
EndFunc   ;==>_FB_GetSID

Func _FB_DestroySID()
	_FB_SetSID("0000000000000000")
EndFunc   ;==>_FB_DestroySID

Func _FB_SetSID($newsid)
	__FBCompat_Select()
	$sid = $newsid
	_FSBFB_SetSID($newsid)
EndFunc   ;==>_FB_SetSID

Func _FB_GetSimpelXMLObject($string, $node)
	Local $objects = StringRegExp($string, "<(" & $node & ")>(.*?)</" & $node & ">", 1)
	If Not @error Then Return $objects[1]
	Return ""
EndFunc   ;==>_FB_GetSimpelXMLObject

Func _FB_Shutdown()
	If $__g_iFBCompat_Session > 0 Then
		_FSBFB_Close($__g_iFBCompat_Session)
		$__g_iFBCompat_Session = 0
	EndIf
	$hOpen = 0
	$hConnect = 0
EndFunc   ;==>_FB_Shutdown

Func _FB_HttpBuildQuery($querydata)
	If UBound($querydata, 2) < 1 Then
		_FB_Logfile('_FB_HttpBuildQuery: Error: Aborted due to invalid array (sid is minnimum)')
		Return SetError(1, 0, "")
	EndIf
	Return __FSBFB_BuildQuery($querydata, False)
EndFunc   ;==>_FB_HttpBuildQuery

Func _FB_logout()
	__FBCompat_Select()
	Local $iRet = _FSBFB_Logout()
	$sid = _FSBFB_GetSID()
	Return $iRet
EndFunc   ;==>_FB_logout

Func _FB_IsLoggedIn()
	__FBCompat_Select()
	Local $iRet = _FSBFB_IsLoggedIn()
	$sid = _FSBFB_GetSID()
	Return $iRet
EndFunc   ;==>_FB_IsLoggedIn

; Returns [3][2] as before: [1][0] = SID, [2][0] = challenge
Func _FB_GetLoginSIDxml($xmlpage)
	Local $xmldata[3][2] = [["nolongerused", "0"], ["SID", "0000000000000000"], ["Challenge", ""]]
	If StringInStr($xmlpage, "<SessionInfo>") = 0 Then
		_FB_Logfile("_FB_GetLoginSIDxml: Error: SessionInfo was not found")
		Return SetError(1, 0, $xmldata)
	EndIf
	$xmldata[1][0] = __FSBFB_XmlGet($xmlpage, "SID")
	$xmldata[2][0] = __FSBFB_XmlGet($xmlpage, "Challenge")
	Return $xmldata
EndFunc   ;==>_FB_GetLoginSIDxml

; Login now with PBKDF2 (FRITZ!OS >= 7.24) or MD5 and automatic user detection
Func _FB_LogIn()
	__FBCompat_Select()
	_FSBFB_Login()
	If @error Then
		_FB_Logfile("_FB_LogIn: " & _FSBFB_GetLastError(), 1)
		$sid = "0000000000000000"
		Return 0
	EndIf
	$sid = _FSBFB_GetSID()
	Return 1
EndFunc   ;==>_FB_LogIn

Func _FB_AddOrUpdateFieldIn2DArray($array, $fieldname, $data = "")
	For $i = 0 To UBound($array) - 1
		If $array[$i][0] == $fieldname Then
			$array[$i][1] = $data
			Return $array
		EndIf
	Next
	ReDim $array[UBound($array) + 1][2]
	$array[UBound($array) - 1][0] = $fieldname
	$array[UBound($array) - 1][1] = $data
	Return $array
EndFunc   ;==>_FB_AddOrUpdateFieldIn2DArray

Func _FB_GetFieldDataIn2DArray($array, $fieldname)
	For $i = 0 To UBound($array) - 1
		If $array[$i][0] == $fieldname Then Return $array[$i][1]
	Next
	Return SetError(1, 0, "")
EndFunc   ;==>_FB_GetFieldDataIn2DArray

Func _FB_DeleteFieldIn2DArray($array, $fieldname)
	For $i = 0 To UBound($array) - 1
		If $array[$i][0] == $fieldname Then
			_ArrayDelete($array, $i)
			ExitLoop
		EndIf
	Next
	Return $array
EndFunc   ;==>_FB_DeleteFieldIn2DArray

Func _URIEncode($sData)
	; RFC 3986, spaces as "+" as in the old version
	Return StringReplace(_FSBFB_UrlEncode($sData), "%20", "+")
EndFunc   ;==>_URIEncode

Func _URIDecode($sData)
	Return _FSBFB_UrlDecode($sData)
EndFunc   ;==>_URIDecode

Func _RandomText($length)
	Local $text = "", $temp
	For $i = 1 To $length
		$temp = Random(55, 116, 1)
		$text &= Chr($temp + 6 * ($temp > 90) - 7 * ($temp < 65))
	Next
	Return $text
EndFunc   ;==>_RandomText

Func _FB_UniqueID($prefix = "", $more_entropy = False)
	Local $unique = ""
	For $counter = 1 To ($more_entropy ? 13 : 23)
		$unique &= Random(0, 9, 1)
	Next
	Return $prefix & $unique
EndFunc   ;==>_FB_UniqueID

Func _FB_GetDelimiter()
	Return "---------------------------" & _FB_UniqueID()
EndFunc   ;==>_FB_GetDelimiter

Func TextBetween($text, $starttag, $endtag, $casesensebegin = 0, $occurencebegin = 1, $casesenseend = 0, $occurenceend = -1)
	If StringInStr($text, $starttag, $casesensebegin, $occurencebegin) And StringInStr($text, $endtag, $casesenseend, $occurenceend) Then
		Local $begin = StringInStr($text, $starttag, $casesensebegin, $occurencebegin) + StringLen($starttag)
		Local $end = StringInStr($text, $endtag, $casesenseend, $occurenceend)
		If $end > $begin Then Return StringMid($text, $begin, $end - $begin)
		Return SetError(1, 0, "")
	EndIf
	Return SetError(2, 0, "")
EndFunc   ;==>TextBetween

Func Base64Encode($vInput)
	$vInput = Binary($vInput)
	Local $tInput = DllStructCreate("byte[" & BinaryLen($vInput) & "]")
	DllStructSetData($tInput, 1, $vInput)
	Local $aCall = DllCall("Crypt32.dll", "bool", "CryptBinaryToStringA", "struct*", $tInput, "dword", DllStructGetSize($tInput), "dword", 1, "ptr", 0, "dword*", 0)
	If @error Or Not $aCall[0] Then Return SetError(1, 0, "")
	Local $tOut = DllStructCreate("char[" & $aCall[5] & "]")
	$aCall = DllCall("Crypt32.dll", "int", "CryptBinaryToStringA", "struct*", $tInput, "dword", DllStructGetSize($tInput), "dword", 1, "struct*", $tOut, "dword*", DllStructGetSize($tOut))
	If @error Or Not $aCall[0] Then Return SetError(2, 0, "")
	Return DllStructGetData($tOut, 1)
EndFunc   ;==>Base64Encode
