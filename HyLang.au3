#RequireAdmin
#include <GUIConstantsEx.au3>
#include <File.au3>
#include <MsgBoxConstants.au3>
#include <Array.au3>
#include <StaticConstants.au3>
#include <EditConstants.au3>
#include <WindowsConstants.au3>
#include <GuiComboBox.au3>
#include <Misc.au3>

; --- 1. KONFIGURACE A KONSTANTY ---
Global Const $AppName = "HyLang Installer"
Global Const $Version = "1.4.7"
Global Const $ConfigDir = @AppDataDir & "\HyLang"
Global Const $ConfigPath = $ConfigDir & "\config.ini"
Global Const $LogPath = $ConfigDir & "\install_log.txt"
Global Const $BackupBaseFolder = $ConfigDir & "\Backups"
Global Const $DiscordURL = "https://discord.gg/s4NGC9UUZ3"
Global Const $GitHubRepo = "vaclavec/HyLang" ; Ponecháno, nebo změnit na nové repo

; --- 2. GLOBÁLNÍ PROMĚNNÉ (Deklarace) ---
; CurseForge
Global $API_KEY = ""
Global $g_ProjectID = "" ; Výchozí ID
Global $g_CF_Data[1][2]

; Cesty
Global $RelShared = "\install\release\package\game\latest\Client\Data\Shared"
Global $RelAssetsZip = "\install\release\package\game\latest\Assets.zip"
Global $RelAssetsDir = "\install\release\package\game\latest\Assets"
Global $g_HytalePath = ""
Global $g_AutoBackup = "0"
Global $g_GuideShown = "0"
Global $g_CurrentLang = "EN"
Global $g_LangData[1][11] ; Key, CZ, EN, DE, UA, JP, PIRATE, PL, SK, FR, CZ_PIRATE

; GUI Prvky (Deklarujeme předem pro bezpečnost)
Global $hGUI = -1
Global $mFile = -1, $miRefresh = -1, $miExit = -1, $mView = -1, $miViewInst = -1, $miViewBack = -1, $miViewSett = -1, $mLang = -1, $miLangCZ = -1, $miLangEN = -1, $miLangDE = -1, $miLangUA = -1, $miLangJP = -1, $miLangPIRATE = -1, $miLangPL = -1, $miLangSK = -1, $miLangFR = -1, $miLangCZPIRATE = -1, $mHelp = -1, $miGuide = -1, $miWarning = -1, $miAbout = -1
Global $g_bMenuVisible = True
Global $lblTitle = -1, $lblCF = -1, $lblPath = -1, $lblStatus = -1, $lblFooter = -1, $lblBackupTitle = -1
Global $comboCFVersions = -1, $btnRefreshCF = -1
Global $lblProjectID = -1, $inpProjectID = -1, $btnInstall = -1, $btnInstallLocal = -1, $btnUninstall = -1, $progressBar = -1, $cbForceFix = -1
Global $g_bAltMenuIntent = False
Global $g_bUpdateWarningShown = False
Global $comboBackups = -1, $btnRestore = -1, $btnBackupNow = -1, $btnOpenBackups = -1
Global $cbSetAutoBackup = -1, $inpPath = -1, $btnPathBrowse = -1, $btnSaveSettings = -1, $btnExportConfig = -1, $btnImportConfig = -1
Global $btnCheckUpdate = -1, $btnDiscord = -1, $btnOpenLog = -1

; --- 3. POMOCNÉ FUNKCE (Musí být definovány před použitím v inicializaci) ---
; Pole pro prvky záložek
Global $aTab1_Ctrls[1], $aTab2_Ctrls[1], $aTab3_Ctrls[1]

Func _Max($a, $b)
    If $a > $b Then Return $a
    Return $b
EndFunc

Func _Log($message, $bToStatus = False)
    Local $hFile = FileOpen($LogPath, 1 + 8) ; Append mode
    If $hFile <> -1 Then
        FileWriteLine($hFile, "[" & @YEAR & "-" & @MON & "-" & @MDAY & " " & @HOUR & ":" & @MIN & ":" & @SEC & "] " & $message)
        FileClose($hFile)
    EndIf
    ; Aktualizace GUI pouze pokud je vyžádáno
    If $bToStatus And $lblStatus <> -1 And GUICtrlGetHandle($lblStatus) <> 0 Then
        GUICtrlSetData($lblStatus, $message)
    EndIf
EndFunc

Func _ForceDarkMode()
    ; Pokus o vynucení tmavého režimu pro aplikaci (včetně menu na novějších Windows)
    ; Ordinal 135 = SetPreferredAppMode (Win 10 1903+)
    DllCall("uxtheme.dll", "hresult", 135, "int", 2)
    ; Ordinal 132 = AllowDarkModeForApp (Starší Win 10)
    DllCall("uxtheme.dll", "hresult", 132, "bool", True)
EndFunc

; --- 4. INICIALIZACE DAT ---
If Not FileExists($ConfigDir) Then DirCreate($ConfigDir)
If Not FileExists($BackupBaseFolder) Then DirCreate($BackupBaseFolder)

$g_HytalePath = IniRead($ConfigPath, "Settings", "HytalePath", "")
$g_AutoBackup = IniRead($ConfigPath, "Settings", "AutoBackup", "0")
$g_GuideShown = IniRead($ConfigPath, "Settings", "GuideShown", "0")
$g_CurrentLang = IniRead($ConfigPath, "Settings", "Language", "EN")
$g_ProjectID = IniRead($ConfigPath, "Settings", "ProjectID", "1432777")
Global $g_InstalledLang = IniRead($ConfigPath, "Settings", "InstalledLang", "")

; Pokus o autodetekci, pokud cesta chybí
If $g_HytalePath == "" Then
    Local $aPaths[5]
    $aPaths[0] = @AppDataDir & "\Hytale"
    $aPaths[1] = "C:\Riot Games\Hytale"
    $aPaths[2] = @LocalAppDataDir & "\Hytale"
    $aPaths[3] = "D:\Riot Games\Hytale"
    $aPaths[4] = "C:\Program Files\Hytale"
    
    For $i = 0 To UBound($aPaths) - 1
        If _IsValidHytalePath($aPaths[$i]) Then
            $g_HytalePath = $aPaths[$i]
            _Log(_Lang("STATUS_AUTO_PATH") & " " & $g_HytalePath, True)
            ExitLoop
        EndIf
    Next
EndIf

; Detekce struktury složek (pokud je cesta známa)
If $g_HytalePath <> "" Then _DetectPaths($g_HytalePath)

; Inicializace jazyků
_InitLang()

; --- 5. GUI KONSTRUKCE ---
_ForceDarkMode()
$hGUI = GUICreate($AppName, 500, 320, -1, -1, BitOR($WS_SYSMENU, $WS_MINIMIZEBOX, $WS_MAXIMIZEBOX, $WS_SIZEBOX))
GUISetBkColor(0x000000) ; Černá pro lepší kontrast Acrylic efektu

; Nadpis
$lblTitle = GUICtrlCreateLabel(_Lang("TITLE"), 10, 10, 480, 30, $SS_CENTER)
GUICtrlSetFont(-1, 16, 800, 0, "Segoe UI")
GUICtrlSetColor(-1, 0xFFFFFF)
GUICtrlSetBkColor(-1, $GUI_BKCOLOR_TRANSPARENT)
GUICtrlSetResizing(-1, $GUI_DOCKTOP + $GUI_DOCKHCENTER)

; Menu Bar
$mFile = GUICtrlCreateMenu(_Lang("MENU_FILE"))
$miRefresh = GUICtrlCreateMenuItem(_Lang("MENU_REFRESH"), $mFile)
$miExit = GUICtrlCreateMenuItem(_Lang("MENU_EXIT"), $mFile)

$mView = GUICtrlCreateMenu(_Lang("MENU_VIEW"))
$miViewInst = GUICtrlCreateMenuItem(_Lang("MENU_VIEW_INST"), $mView)
$miViewBack = GUICtrlCreateMenuItem(_Lang("MENU_VIEW_BACK"), $mView)
$miViewSett = GUICtrlCreateMenuItem(_Lang("MENU_VIEW_SETT"), $mView)

$mLang = GUICtrlCreateMenu(_Lang("MENU_LANG"))
$miLangCZ = GUICtrlCreateMenuItem("Čeština", $mLang)
$miLangEN = GUICtrlCreateMenuItem("English", $mLang)
$miLangDE = GUICtrlCreateMenuItem("Deutsch", $mLang)
$miLangUA = GUICtrlCreateMenuItem("Українська", $mLang)
$miLangJP = GUICtrlCreateMenuItem("日本語", $mLang)
$miLangPIRATE = GUICtrlCreateMenuItem("Pirate Speak", $mLang)
$miLangPL = GUICtrlCreateMenuItem("Polski", $mLang)
$miLangSK = GUICtrlCreateMenuItem("Slovenčina", $mLang)
$miLangFR = GUICtrlCreateMenuItem("Français", $mLang)
$miLangCZPIRATE = GUICtrlCreateMenuItem("Pirátská čeština", $mLang)

$mHelp = GUICtrlCreateMenu(_Lang("MENU_HELP"))
$miGuide = GUICtrlCreateMenuItem(_Lang("MENU_GUIDE"), $mHelp)
$miWarning = GUICtrlCreateMenuItem(_Lang("MENU_WARNING"), $mHelp)
$miAbout = GUICtrlCreateMenuItem(_Lang("MENU_ABOUT"), $mHelp)

; --- OBSAH ZÁLOŽEK (Vykresleno přímo na GUI pro průhlednost) ---

; 1. INSTALACE
$lblProjectID = GUICtrlCreateLabel(_Lang("LBL_PROJECT_ID"), 85, 45, 150, 15)
GUICtrlSetColor(-1, 0xDDDDDD)
GUICtrlSetBkColor(-1, $GUI_BKCOLOR_TRANSPARENT)

$inpProjectID = GUICtrlCreateInput($g_ProjectID, 85, 65, 100, 25)
_SetDarkTheme($inpProjectID)
GUICtrlSetBkColor(-1, 0x252525)
GUICtrlSetColor(-1, 0xFFFFFF)

$btnRefreshCF = GUICtrlCreateButton("🔄", 190, 65, 30, 25)
GUICtrlSetBkColor(-1, 0x444444)
GUICtrlSetColor(-1, 0xFFFFFF)
_FixDark($btnRefreshCF)

$comboCFVersions = GUICtrlCreateCombo(_Lang("LOADING"), 230, 65, 185, 25, BitOR($CBS_DROPDOWNLIST, $WS_VSCROLL))
_SetDarkTheme($comboCFVersions)

$btnInstall = GUICtrlCreateButton(_Lang("BTN_INSTALL"), 85, 100, 150, 35)
GUICtrlSetBkColor(-1, 0x2ECC71)
GUICtrlSetColor(-1, 0xFFFFFF)
GUICtrlSetFont(-1, 10, 600, 0, "Segoe UI")
GUICtrlSetCursor(-1, 0)
_FixDark($btnInstall)

$btnInstallLocal = GUICtrlCreateButton(_Lang("BTN_INSTALL_LOCAL"), 245, 100, 170, 35)
GUICtrlSetBkColor(-1, 0x3498DB)
GUICtrlSetColor(-1, 0xFFFFFF)
GUICtrlSetFont(-1, 10, 600, 0, "Segoe UI")
GUICtrlSetCursor(-1, 0)
_FixDark($btnInstallLocal)

$btnUninstall = GUICtrlCreateButton(_Lang("BTN_UNINSTALL"), 85, 145, 330, 30)
GUICtrlSetBkColor(-1, 0xE74C3C)
GUICtrlSetColor(-1, 0xDDDDDD)
_FixDark($btnUninstall)

$progressBar = GUICtrlCreateProgress(50, 185, 400, 10)
GUICtrlSetState(-1, $GUI_HIDE)

$cbForceFix = GUICtrlCreateCheckbox(" " & _Lang("CB_FORCE_FIX"), 100, 200, 300, 25)
GUICtrlSetColor(-1, 0xDDDDDD)
GUICtrlSetBkColor(-1, $GUI_BKCOLOR_TRANSPARENT)
_FixDark($cbForceFix)

; 2. ZÁLOHY
$lblBackupTitle = GUICtrlCreateLabel(_Lang("LBL_BACKUP_SELECT"), 85, 50, 300, 20)
GUICtrlSetColor(-1, 0xDDDDDD)
GUICtrlSetBkColor(-1, $GUI_BKCOLOR_TRANSPARENT)

$comboBackups = GUICtrlCreateCombo("", 85, 70, 250, 30, BitOR($CBS_DROPDOWNLIST, $WS_VSCROLL))
_SetDarkTheme($comboBackups)
$btnRestore = GUICtrlCreateButton(_Lang("BTN_RESTORE"), 345, 70, 70, 25)
GUICtrlSetBkColor(-1, 0x444444)
GUICtrlSetColor(-1, 0xFFFFFF)
_FixDark($btnRestore)

$btnBackupNow = GUICtrlCreateButton(_Lang("BTN_BACKUP_NOW"), 85, 110, 160, 30)
GUICtrlSetBkColor(-1, 0x444444)
GUICtrlSetColor(-1, 0xFFFFFF)
_FixDark($btnBackupNow)
$btnOpenBackups = GUICtrlCreateButton("📂 " & _Lang("BTN_OPEN_BACKUPS"), 255, 110, 160, 30)
GUICtrlSetBkColor(-1, 0x444444)
GUICtrlSetColor(-1, 0xFFFFFF)
_FixDark($btnOpenBackups)

$cbSetAutoBackup = GUICtrlCreateCheckbox(" " & _Lang("CB_AUTO_BACKUP"), 150, 160, 300, 20)
GUICtrlSetColor(-1, 0xDDDDDD)
GUICtrlSetBkColor(-1, $GUI_BKCOLOR_TRANSPARENT)
_FixDark($cbSetAutoBackup)
If $g_AutoBackup == "1" Then GUICtrlSetState($cbSetAutoBackup, $GUI_CHECKED)

; 3. NASTAVENÍ
$lblPath = GUICtrlCreateLabel(_Lang("LBL_GAME_PATH"), 50, 50, 200, 20)
GUICtrlSetColor(-1, 0xDDDDDD)
GUICtrlSetBkColor(-1, $GUI_BKCOLOR_TRANSPARENT)

$inpPath = GUICtrlCreateInput($g_HytalePath, 50, 70, 350, 25, $ES_READONLY)
_SetDarkTheme($inpPath)
GUICtrlSetBkColor(-1, 0x252525)
GUICtrlSetColor(-1, 0xFFFFFF)

$btnPathBrowse = GUICtrlCreateButton("...", 410, 70, 40, 25)
GUICtrlSetBkColor(-1, 0x444444)
GUICtrlSetColor(-1, 0xFFFFFF)
_FixDark($btnPathBrowse)
$btnSaveSettings = GUICtrlCreateButton(_Lang("BTN_SAVE_SETTINGS"), 50, 110, 120, 30)
GUICtrlSetBkColor(-1, 0x95A5A6)
_FixDark($btnSaveSettings)
$btnExportConfig = GUICtrlCreateButton(_Lang("BTN_EXPORT"), 180, 110, 80, 30)
GUICtrlSetBkColor(-1, 0x444444)
GUICtrlSetColor(-1, 0xFFFFFF)
_FixDark($btnExportConfig)
$btnImportConfig = GUICtrlCreateButton(_Lang("BTN_IMPORT"), 270, 110, 80, 30)
GUICtrlSetBkColor(-1, 0x444444)
GUICtrlSetColor(-1, 0xFFFFFF)
_FixDark($btnImportConfig)

; Další tlačítka v nastavení
$btnCheckUpdate = GUICtrlCreateButton(_Lang("BTN_CHECK_UPDATE"), 80, 170, 140, 30)
GUICtrlSetBkColor(-1, 0x444444)
GUICtrlSetColor(-1, 0xFFFFFF)
_FixDark($btnCheckUpdate)
$btnDiscord = GUICtrlCreateButton("Discord", 230, 170, 100, 30)
GUICtrlSetBkColor(-1, 0x5865F2)
GUICtrlSetColor(-1, 0xFFFFFF)
GUICtrlSetFont(-1, 10, 600, 0, "Segoe UI")
GUICtrlSetCursor(-1, 0)
_FixDark($btnDiscord)

$btnOpenLog = GUICtrlCreateButton(_Lang("BTN_LOG"), 340, 170, 80, 30)
GUICtrlSetBkColor(-1, 0x444444)
GUICtrlSetColor(-1, 0xFFFFFF)
_FixDark($btnOpenLog)

; Definice skupin prvků
Global $aTab1_Temp = [$lblProjectID, $inpProjectID, $comboCFVersions, $btnRefreshCF, $btnInstall, $btnInstallLocal, $btnUninstall, $progressBar, $cbForceFix]
$aTab1_Ctrls = $aTab1_Temp

Global $aTab2_Temp = [$lblBackupTitle, $comboBackups, $btnRestore, $btnBackupNow, $btnOpenBackups, $cbSetAutoBackup]
$aTab2_Ctrls = $aTab2_Temp

Global $aTab3_Temp = [$lblPath, $inpPath, $btnPathBrowse, $btnSaveSettings, $btnExportConfig, $btnImportConfig, $btnCheckUpdate, $btnDiscord, $btnOpenLog]
$aTab3_Ctrls = $aTab3_Temp


; Footer (Mimo záložky)
$lblStatus = GUICtrlCreateLabel(_Lang("STATUS_READY"), 10, 240, 480, 25, $SS_CENTER)
GUICtrlSetFont(-1, 10, 800)
GUICtrlSetColor(-1, 0x38BDF8)
GUICtrlSetBkColor(-1, $GUI_BKCOLOR_TRANSPARENT)
GUICtrlSetResizing(-1, $GUI_DOCKBOTTOM + $GUI_DOCKHCENTER)

; $lblFooter = GUICtrlCreateLabel("v" & $Version & " | " & @YEAR & " HyLang", 10, 290, 480, 20, $SS_CENTER)
; GUICtrlSetColor(-1, 0x666666)
; GUICtrlSetBkColor(-1, $GUI_BKCOLOR_TRANSPARENT)
; GUICtrlSetResizing(-1, $GUI_DOCKBOTTOM + $GUI_DOCKHCENTER)

; Aktivace GUI
GUISetState(@SW_SHOW)
_SetGlassEffect($hGUI)
_SetDarkTitleBar($hGUI)
GUIRegisterMsg($WM_SYSCOMMAND, "WM_SYSCOMMAND")
GUIRegisterMsg($WM_SYSKEYUP, "WM_SYSKEYUP")
GUIRegisterMsg($WM_GETMINMAXINFO, "WM_GETMINMAXINFO")

; Načtení dat
_PopulateCFVersions()
_RefreshBackupList()
_UpdateUIState()
_UpdateGUILanguage() ; Nastaví checkmarky v menu
_SwitchTab(0) ; Zobrazit první záložku

If $g_GuideShown == "0" Then
    _ShowGuide()
    IniWrite($ConfigPath, "Settings", "GuideShown", "1")
EndIf

; --- 6. HLAVNÍ SMYČKA ---
While 1
    Switch GUIGetMsg()
        Case $miViewInst
            _SwitchTab(0)
        Case $miViewBack
            _SwitchTab(1)
        Case $miViewSett
            _SwitchTab(2)
        Case $miLangCZ
            _SetLang("CZ")
        Case $miLangEN
            _SetLang("EN")
        Case $miLangDE
            _SetLang("DE")
        Case $miLangUA
            _SetLang("UA")
        Case $miLangJP
            _SetLang("JP")
        Case $miLangPIRATE
            _SetLang("PIRATE")
        Case $miLangPL
            _SetLang("PL")
        Case $miLangSK
            _SetLang("SK")
        Case $miLangFR
            _SetLang("FR")
        Case $miLangCZPIRATE
            _SetLang("CZ_PIRATE")
        Case $miRefresh
            _Log("Obnovuji data aplikace...", True)
            If $g_HytalePath <> "" Then _DetectPaths($g_HytalePath)
            _PopulateCFVersions()
            _RefreshBackupList()
            _UpdateUIState()
        Case $miExit
            Exit
        Case $miGuide
            _ShowGuide()
        Case $miWarning
            MsgBox(48, _Lang("MENU_WARNING"), _Lang("MSG_WARNING_TEXT"))
        Case $miAbout
            MsgBox(64, _Lang("MENU_ABOUT"), $AppName & @CRLF & "Verze: " & $Version & @CRLF & @CRLF & _Lang("MSG_ABOUT_TEXT"))
        Case $GUI_EVENT_CLOSE
            Exit
        Case $btnOpenBackups
            ShellExecute($BackupBaseFolder)
        Case $btnRefreshCF
            _PopulateCFVersions()
        Case $btnPathBrowse
            _SelectPath()
        Case $btnExportConfig
            _ExportConfig()
        Case $btnImportConfig
            _ImportConfig()
        Case $btnSaveSettings
            _SaveConfig()
            _Log(_Lang("STATUS_SETTINGS_SAVED"), True)
        Case $btnCheckUpdate
            _CheckGitHubUpdate(True)
        Case $btnInstall
            _InstallFromCF()
        Case $btnInstallLocal
            _InstallFromLocal()
        Case $btnUninstall
            _Uninstall()
        Case $btnBackupNow
            _BackupAutomatic("Manual")
        Case $btnRestore
            _RestoreFromCombo()
        Case $btnDiscord
            ShellExecute($DiscordURL)
        Case $btnOpenLog
            If FileExists($LogPath) Then ShellExecute($LogPath)
    EndSwitch
WEnd

; --- 7. LOGICKÉ FUNKCE ---

Func _SwitchTab($iTab)
    ; Skrýt vše
    For $i = 0 To UBound($aTab1_Ctrls) - 1
        GUICtrlSetState($aTab1_Ctrls[$i], $GUI_HIDE)
    Next
    For $i = 0 To UBound($aTab2_Ctrls) - 1
        GUICtrlSetState($aTab2_Ctrls[$i], $GUI_HIDE)
    Next
    For $i = 0 To UBound($aTab3_Ctrls) - 1
        GUICtrlSetState($aTab3_Ctrls[$i], $GUI_HIDE)
    Next
    
    ; Zobrazit vybrané
    Local $aShow
    Switch $iTab
        Case 0
            $aShow = $aTab1_Ctrls
            GUICtrlSetState($miViewInst, $GUI_CHECKED)
            GUICtrlSetState($miViewBack, $GUI_UNCHECKED)
            GUICtrlSetState($miViewSett, $GUI_UNCHECKED)
        Case 1
            $aShow = $aTab2_Ctrls
            GUICtrlSetState($miViewInst, $GUI_UNCHECKED)
            GUICtrlSetState($miViewBack, $GUI_CHECKED)
            GUICtrlSetState($miViewSett, $GUI_UNCHECKED)
        Case 2
            $aShow = $aTab3_Ctrls
            GUICtrlSetState($miViewInst, $GUI_UNCHECKED)
            GUICtrlSetState($miViewBack, $GUI_UNCHECKED)
            GUICtrlSetState($miViewSett, $GUI_CHECKED)
    EndSwitch
    
    For $i = 0 To UBound($aShow) - 1
        GUICtrlSetState($aShow[$i], $GUI_SHOW)
    Next
EndFunc

Func _ShowGuide()
    MsgBox(64, _Lang("MENU_GUIDE"), _Lang("MSG_GUIDE_TEXT"))
EndFunc

Func _SetGlassEffect($hWnd)
    Local $tAccent = DllStructCreate("int AccentState;int AccentFlags;int GradientColor;int AnimationId")
    DllStructSetData($tAccent, 1, 4) ; 4 = ACCENT_ENABLE_ACRYLICBLURBEHIND (Moderní blur s tónováním)
    DllStructSetData($tAccent, 3, 0xAA000000) ; Tmavý tint (AABBGGRR) - AA = více průhledné
    Local $tData = DllStructCreate("int Attribute;ptr Data;int SizeOfData")
    DllStructSetData($tData, 1, 19)
    DllStructSetData($tData, 2, DllStructGetPtr($tAccent))
    DllStructSetData($tData, 3, DllStructGetSize($tAccent))
    DllCall("user32.dll", "bool", "SetWindowCompositionAttribute", "hwnd", $hWnd, "struct*", $tData)
EndFunc

Func _HttpRequest($url, $method = "GET", $isCurse = False)
    Local $oHTTP = ObjCreate("WinHttp.WinHttpRequest.5.1")
    If Not IsObj($oHTTP) Then Return ""
    $oHTTP.Open($method, $url, False)
    $oHTTP.SetTimeouts(5000, 5000, 15000, 15000)
    $oHTTP.SetRequestHeader("User-Agent", "Hytale-Toolkit-Client")
    If $isCurse Then $oHTTP.SetRequestHeader("x-api-key", $API_KEY)
    $oHTTP.Send()
    Return $oHTTP.ResponseText
EndFunc

Func _PopulateCFVersions()
    Local $sID = GUICtrlRead($inpProjectID)
    If $sID == "" Then $sID = $g_ProjectID
    GUICtrlSetData($comboCFVersions, _Lang("LOADING"))
    Local $sUrl = "https://api.curseforge.com/v1/mods/" & $sID & "/files"
    Local $sData = _HttpRequest($sUrl, "GET", True)
    If @error Or $sData == "" Then
        _Log(_Lang("LOG_API_FAIL"), True)
        GUICtrlSetData($comboCFVersions, _Lang("API_ERROR"))
        Return
    EndIf
    Local $aNames = StringRegExp($sData, '"displayName":"(.*?)"', 3)
    Local $aUrls = StringRegExp($sData, '"downloadUrl":"(.*?)"', 3)
    
    If Not IsArray($aNames) Then
        GUICtrlSetData($comboCFVersions, _Lang("NO_VERSIONS"))
        Return
    EndIf
    
    Local $sList = ""
    Local $iCount = UBound($aNames)
    If IsArray($aUrls) Then
        If UBound($aUrls) < $iCount Then $iCount = UBound($aUrls)
    Else
        $iCount = 0
    EndIf

    If $iCount > 0 Then
        ReDim $g_CF_Data[$iCount][2]
        For $i = 0 To $iCount - 1
            $sList &= $aNames[$i] & "|"
            $g_CF_Data[$i][0] = $aNames[$i]
            $g_CF_Data[$i][1] = $aUrls[$i]
        Next
        $sList = StringTrimRight($sList, 1)
        GUICtrlSetData($comboCFVersions, $sList)
        Local $aTmp = StringSplit($sList, "|")
        If @error = 0 And IsArray($aTmp) Then GUICtrlSetData($comboCFVersions, $aTmp[1])
    Else
        GUICtrlSetData($comboCFVersions, _Lang("PARSE_ERROR"))
    EndIf
EndFunc

Func _InstallFromCF()
    Local $selName = GUICtrlRead($comboCFVersions)
    Local $dUrl = ""
    For $i = 0 To UBound($g_CF_Data) - 1
        If $g_CF_Data[$i][0] == $selName Then
            $dUrl = $g_CF_Data[$i][1]
            ExitLoop
        EndIf
    Next
    If $dUrl == "" Then Return MsgBox(16, _Lang("MSG_ERROR"), _Lang("MSG_SELECT_VERSION"))

    _Log(_Lang("LOG_START_INSTALL") & " " & $selName, True)
    _Log(_Lang("LOG_DEBUG_URL") & " " & $dUrl)

    Local $zip = @TempDir & "\hytale_cz.zip"
    
    _Log(_Lang("STATUS_DOWNLOADING"), True)
    GUICtrlSetState($progressBar, $GUI_SHOW)
    Local $hDownload = InetGet($dUrl, $zip, 1, 1)
    Do
        Sleep(50)
        Local $dInfo = InetGetInfo($hDownload)
        If $dInfo[1] > 0 Then
            GUICtrlSetData($progressBar, Int(($dInfo[0] / $dInfo[1]) * 100))
        EndIf
    Until InetGetInfo($hDownload, 2)
    InetClose($hDownload)

    If Not FileExists($zip) Then
        _Log("CHYBA: Stažení selhalo. Soubor neexistuje: " & $zip, True)
        MsgBox(16, _Lang("MSG_ERROR"), _Lang("MSG_DOWNLOAD_FAIL"))
        Return
    EndIf
    _Log(StringFormat(_Lang("LOG_DEBUG_DOWNLOADED"), FileGetSize($zip)))

    _CoreInstall($zip)
    FileDelete($zip)
EndFunc

Func _InstallFromLocal()
    Local $sFile = FileOpenDialog(_Lang("BTN_INSTALL_LOCAL"), @DesktopDir, "Zip Archives (*.zip)", 1, "", $hGUI)
    If @error Then Return
    _Log(_Lang("LOG_LOCAL_FILE") & " " & $sFile, True)
    _CoreInstall($sFile)
EndFunc

Func _CoreInstall($sZipFile)
    If $g_HytalePath == "" Then Return MsgBox(48, _Lang("MSG_PATH"), _Lang("MSG_SET_PATH"))
    If Not _IsValidHytalePath($g_HytalePath) Then Return MsgBox(16, _Lang("MSG_ERROR"), _Lang("MSG_INVALID_PATH"))
    If ProcessExists("Hytale.exe") Then Return MsgBox(16, _Lang("MSG_ERROR"), _Lang("MSG_CLOSE_GAME"))

    If GUICtrlRead($cbSetAutoBackup) == $GUI_CHECKED Then _BackupAutomatic("Auto")

    Local $dest = @TempDir & "\hytale_temp"
    If FileExists($dest) Then DirRemove($dest, 1)

    _Log(_Lang("STATUS_UNZIPPING"), True)
    GUICtrlSetState($progressBar, $GUI_SHOW)
    GUICtrlSetData($progressBar, 25)
    Sleep(100) ; Krátká pauza pro překreslení GUI před náročnou operací
    
    If Not _Unzip($sZipFile, $dest) Then
        _Log("CHYBA: Rozbalení selhalo do: " & $dest, True)
        MsgBox(16, _Lang("MSG_ERROR"), _Lang("MSG_UNZIP_FAIL"))
        GUICtrlSetState($progressBar, $GUI_HIDE)
        Return
    EndIf
    _Log(_Lang("LOG_DEBUG_UNZIPPED"))
    GUICtrlSetData($progressBar, 75)

    ; Záloha fontů
    Local $sFontsDir = $g_HytalePath & $RelShared & "\Fonts"
    Local $sFontsBackup = $g_HytalePath & $RelShared & "\Fonts_backup"
    If FileExists($sFontsDir) And Not FileExists($sFontsBackup) Then
        DirCopy($sFontsDir, $sFontsBackup)
    EndIf

    _Log(_Lang("STATUS_SEARCHING_DATA"), True)
    ; Hledáme složku "Shared" uvnitř rozbalených dat (rekurzivně)
    Local $sSourceShared = ""
    Local $aSearch = _FileListToArrayRec($dest, "Shared", 2, 1, 0, 1)
    If IsArray($aSearch) Then
        ; Bereme první nalezenou složku Shared
        $sSourceShared = $dest & "\" & $aSearch[1]
    EndIf

    If $sSourceShared == "" Or Not FileExists($sSourceShared) Then
        _Log("CHYBA: Složka 'Shared' nenalezena v archivu.", True)
        MsgBox(16, _Lang("MSG_ERROR"), _Lang("MSG_STRUCT_FAIL"))
        Return
    EndIf

    ; Detekce jazyka v balíčku (hledáme složku v Shared\Language)
    Local $sDetectedLang = ""
    Local $aLangs = _FileListToArray($sSourceShared & "\Language", "*", 2)
    If IsArray($aLangs) Then
        $sDetectedLang = $aLangs[1]
        _Log(_Lang("LOG_LANG_DETECTED") & " " & $sDetectedLang, True)
    EndIf
    
    _Log(_Lang("STATUS_INSTALLING") & ": " & $g_HytalePath & $RelShared, True)

    Local $r = DirCopy($sSourceShared, $g_HytalePath & $RelShared, 1)
    If Not $r Then
        _Log("CHYBA: Kopírování selhalo do " & $g_HytalePath & $RelShared, True)
        MsgBox(16, _Lang("MSG_ERROR"), _Lang("MSG_COPY_FAIL"))
        Return
    EndIf
    
    If $sDetectedLang <> "" Then
        $g_InstalledLang = $sDetectedLang
        IniWrite($ConfigPath, "Settings", "InstalledLang", $g_InstalledLang)
    EndIf

    If GUICtrlRead($cbForceFix) == $GUI_CHECKED Then
        _Log(_Lang("STATUS_FORCE_FIX"), True)
        _ApplyForceFix($dest)
    EndIf
    
    DirRemove($dest, 1)
    _Log(_Lang("MSG_INSTALL_DONE"), True)
    _UpdateUIState()
    GUICtrlSetData($progressBar, 100)
    Sleep(500)
    GUICtrlSetState($progressBar, $GUI_HIDE)
    MsgBox(64, _Lang("MSG_DONE"), _Lang("MSG_INSTALL_DONE"))
EndFunc

Func _Uninstall()
    If $g_HytalePath == "" Then Return MsgBox(48, _Lang("MSG_ERROR"), _Lang("MSG_SET_PATH"))
    If Not _IsValidHytalePath($g_HytalePath) Then Return MsgBox(16, _Lang("MSG_ERROR"), _Lang("MSG_INVALID_PATH"))
    If MsgBox(36, _Lang("BTN_UNINSTALL"), _Lang("MSG_CONFIRM_UNINSTALL")) = 7 Then Return

    _Log(_Lang("STATUS_UNINSTALLING"), True)
    
    ; 1. Primární pokus: Odstranění podle uloženého jazyka
    Local $sLangToRemove = $g_InstalledLang
    If $sLangToRemove == "" Then $sLangToRemove = "cs-CZ" ; Fallback pro starší verze

    Local $langDir = $g_HytalePath & $RelShared & "\Language\" & $sLangToRemove
    If FileExists($langDir) Then 
        DirRemove($langDir, 1)
        _Log(_Lang("LOG_LANG_REMOVED") & " " & $sLangToRemove)
    EndIf
    
    $g_InstalledLang = ""
    IniWrite($ConfigPath, "Settings", "InstalledLang", "")

    ; 2. Fallback: Hledání a odstranění jakýchkoliv složek cs-CZ (pro custom instalace)
    Local $aSearch = _FileListToArrayRec($g_HytalePath, "cs-CZ", 2, 1, 0, 1)
    If IsArray($aSearch) Then
        For $i = 1 To $aSearch[0]
            Local $sFound = $g_HytalePath & "\" & $aSearch[$i]
            If StringInStr($sFound, "Language\cs-CZ") And FileExists($sFound) Then
                DirRemove($sFound, 1)
                _Log(_Lang("STATUS_REMOVING") & " (fallback): " & $sFound)
            EndIf
        Next
    EndIf

    Local $aDir = $g_HytalePath & $RelAssetsDir
    Local $targetLang = $aDir & "\Server\Languages\en-US\server.lang"
    Local $aZip = $g_HytalePath & $RelAssetsZip
    
    If FileExists($aZip & ".backup") Then
        FileMove($aZip & ".backup", $aZip, 1)
        If FileExists($aDir) Then DirRemove($aDir, 1)
    ElseIf FileExists($targetLang) Then
        FileDelete($targetLang)
    EndIf

    Local $sFontsDir = $g_HytalePath & $RelShared & "\Fonts"
    Local $sFontsBackup = $g_HytalePath & $RelShared & "\Fonts_backup"
    If FileExists($sFontsBackup) Then
        If FileExists($sFontsDir) Then DirRemove($sFontsDir, 1)
        DirMove($sFontsBackup, $sFontsDir, 1)
    EndIf

    _Log(_Lang("MSG_UNINSTALL_DONE"), True)
    _UpdateUIState()
    MsgBox(64, _Lang("MSG_DONE"), _Lang("MSG_UNINSTALL_DONE"))
EndFunc

Func _ApplyForceFix($sExtractDir)
    Local $aZip = $g_HytalePath & $RelAssetsZip
    Local $aDir = $g_HytalePath & $RelAssetsDir
    
    If FileExists($aZip) And Not FileExists($aDir) Then
        _Unzip($aZip, $aDir)
        Sleep(2000)
    EndIf
    
    ; Najít server.lang v rozbalených datech (rekurzivně)
    Local $czLang = ""
    Local $aSearch = _FileListToArrayRec($sExtractDir, "server.lang", 1, 1, 0, 1)
    If IsArray($aSearch) Then
        $czLang = $sExtractDir & "\" & $aSearch[1]
    EndIf

    ; Cíl je v Assets složce hry
    Local $target = $aDir & "\Server\Languages\en-US\server.lang"
    
    If $czLang <> "" And FileExists($czLang) Then
        If FileExists($target) Then
            FileSetAttrib($target, "-R")
            FileDelete($target)
        EndIf
        If FileCopy($czLang, $target, 9) Then
            If FileExists($aZip) Then FileMove($aZip, $aZip & ".backup", 1)
        EndIf
    EndIf
EndFunc

Func _BackupAutomatic($prefix = "Backup")
    If $g_HytalePath == "" Then Return
    _Log(_Lang("STATUS_CREATING_BACKUP") & " " & $prefix, True)
    Local $name = $prefix & "_" & @YEAR & @MON & @MDAY & "_" & @HOUR & @MIN & @SEC
    Local $target = $BackupBaseFolder & "\" & $name
    DirCreate($target)
    DirCopy($g_HytalePath & $RelShared, $target & "\Shared", 1)
    If FileExists($g_HytalePath & $RelAssetsZip) Then FileCopy($g_HytalePath & $RelAssetsZip, $target & "\Assets.zip", 1)
    _RefreshBackupList()
EndFunc

Func _RefreshBackupList()
    If Not FileExists($BackupBaseFolder) Then
        GUICtrlSetData($comboBackups, _Lang("NO_BACKUPS"))
        Return
    EndIf
    Local $list = ""
    Local $hSearch = FileFindFirstFile($BackupBaseFolder & "\*")
    If $hSearch = -1 Then
        GUICtrlSetData($comboBackups, _Lang("NO_BACKUPS"))
        Return
    EndIf
    While 1
        Local $sFileName = FileFindNextFile($hSearch)
        If @error Then ExitLoop
        If $sFileName == "." Or $sFileName == ".." Then ContinueLoop
        If StringInStr(FileGetAttrib($BackupBaseFolder & "\" & $sFileName), "D") Then $list &= $sFileName & "|"
    WEnd
    FileClose($hSearch)
    If $list == "" Then
        GUICtrlSetData($comboBackups, _Lang("NO_BACKUPS"))
    Else
        GUICtrlSetData($comboBackups, StringTrimRight($list, 1))
    EndIf
EndFunc

Func _RestoreFromCombo()
    Local $sel = GUICtrlRead($comboBackups)
    If $sel == "" Or $sel == _Lang("NO_BACKUPS") Then Return
    Local $src = $BackupBaseFolder & "\" & $sel
    _Log(_Lang("STATUS_RESTORING_BACKUP") & " " & $sel, True)
    If Not FileExists($src) Then Return
    
    Local $sharedSrc = $src & "\Shared"
    If FileExists($sharedSrc) Then DirCopy($sharedSrc, $g_HytalePath & $RelShared, 1)
    
    If FileExists($src & "\Assets.zip") Then
        FileCopy($src & "\Assets.zip", $g_HytalePath & $RelAssetsZip, 1)
        If FileExists($g_HytalePath & $RelAssetsZip & ".backup") Then FileDelete($g_HytalePath & $RelAssetsZip & ".backup")
    EndIf
    If FileExists($g_HytalePath & $RelAssetsDir) Then DirRemove($g_HytalePath & $RelAssetsDir, 1)
    MsgBox(64, _Lang("MSG_DONE"), _Lang("MSG_RESTORE_DONE"))
    _Log(_Lang("STATUS_RESTORE_DONE"), True)
EndFunc

Func _Unzip($sZipFile, $sDestDir)
    If Not FileExists($sZipFile) Then Return False
    If FileExists($sDestDir) Then DirRemove($sDestDir, 1)
    Local $sCmd = 'powershell.exe -NoProfile -Command "Add-Type -AssemblyName System.IO.Compression.FileSystem; [System.IO.Compression.ZipFile]::ExtractToDirectory(''' & $sZipFile & ''', ''' & $sDestDir & ''')"'
    RunWait($sCmd, "", @SW_HIDE)
    Local $aCheck = _FileListToArray($sDestDir)
    If IsArray($aCheck) Then Return True
    Return False
EndFunc

Func _SaveConfig()
    If GUICtrlRead($cbSetAutoBackup) == $GUI_CHECKED Then
        $g_AutoBackup = "1"
    Else
        $g_AutoBackup = "0"
    EndIf
    IniWrite($ConfigPath, "Settings", "AutoBackup", $g_AutoBackup)
    IniWrite($ConfigPath, "Settings", "HytalePath", $g_HytalePath)
    IniWrite($ConfigPath, "Settings", "Language", $g_CurrentLang)
    IniWrite($ConfigPath, "Settings", "ProjectID", GUICtrlRead($inpProjectID))
    _UpdateUIState()
EndFunc

Func _SelectPath()
    Local $f = FileSelectFolder(_Lang("MSG_SELECT_ROOT"), "")
    If Not @error Then
        $g_HytalePath = $f
        GUICtrlSetData($inpPath, $f)
        _DetectPaths($g_HytalePath)
        _SaveConfig()
        _Log(_Lang("STATUS_PATH_CHANGED") & " " & $f, True)
    EndIf
EndFunc

Func _ExportConfig()
    Local $sFile = FileSaveDialog(_Lang("BTN_EXPORT"), @DesktopDir, "Config Files (*.ini)", 16, "hylang_config.ini", $hGUI)
    If @error Then Return
    FileCopy($ConfigPath, $sFile, 1)
EndFunc

Func _ImportConfig()
    Local $sFile = FileOpenDialog(_Lang("BTN_IMPORT"), @DesktopDir, "Config Files (*.ini)", 1, "", $hGUI)
    If @error Then Return
    If FileCopy($sFile, $ConfigPath, 1) Then
        MsgBox(64, _Lang("TITLE_IMPORT"), _Lang("MSG_IMPORT_DONE"))
        ShellExecute(@ScriptFullPath)
        Exit
    EndIf
EndFunc

Func _FixDark($hWnd)
    Local $h = GUICtrlGetHandle($hWnd)
    If $h <> 0 Then DllCall("uxtheme.dll", "int", "SetWindowTheme", "hwnd", $h, "wstr", "", "wstr", "")
EndFunc

Func _SetDarkTheme($hWnd)
    Local $h = GUICtrlGetHandle($hWnd)
    If $h <> 0 Then DllCall("uxtheme.dll", "int", "SetWindowTheme", "hwnd", $h, "wstr", "DarkMode_Explorer", "wstr", "")
EndFunc

Func _CheckGitHubUpdate($bManual)
    Local $repo = $GitHubRepo
    Local $url = "https://api.github.com/repos/" & $repo & "/releases/latest"
    _Log(_Lang("STATUS_CHECKING_UPDATES"), True)
    Local $s = _HttpRequest($url, "GET", False)
    If $s == "" Then
        If $bManual Then MsgBox(16, _Lang("MSG_ERROR"), _Lang("MSG_GITHUB_ERROR"))
        Return
    EndIf
    Local $aTag = StringRegExp($s, '"tag_name"\s*:\s*"(.*?)"', 3)
    Local $latest = ""
    If IsArray($aTag) Then
        $latest = $aTag[0]
    Else
        Local $aName = StringRegExp($s, '"name"\s*:\s*"(.*?)"', 3)
        If IsArray($aName) Then $latest = $aName[0]
    EndIf
    If $latest == "" Then Return
    
    Local $cur = StringRegExpReplace($Version, '[^0-9\.]', '')
    Local $new = StringRegExpReplace($latest, '[^0-9\.]', '')
    If _IsNewerVersion($new, $cur) Then
        If MsgBox(36, _Lang("BTN_CHECK_UPDATE"), _Lang("MSG_NEW_VERSION") & " " & $latest & @CRLF & _Lang("MSG_UPDATE_QUESTION")) = 6 Then
            Local $aAssets = StringRegExp($s, '"browser_download_url"\s*:\s*"(.*?\.exe)"', 3)
            If IsArray($aAssets) Then
                _SelfUpdate($aAssets[0])
            Else
                ShellExecute("https://github.com/" & $repo & "/releases/latest")
            EndIf
        EndIf
    Else
        _Log(_Lang("STATUS_VERSION_OK"), True)
        If $bManual Then MsgBox(64, _Lang("TITLE_INFO"), _Lang("MSG_VERSION_OK"))
    EndIf
EndFunc

Func _IsNewerVersion($aNew, $aCur)
    If $aNew == $aCur Then Return False
    Local $an = StringSplit($aNew, ".")
    Local $ac = StringSplit($aCur, ".")
    Local $max = _Max(UBound($an)-1, UBound($ac)-1)
    For $i = 1 To $max
        Local $vn = 0
        Local $vc = 0
        If $i <= UBound($an)-1 Then $vn = Number($an[$i])
        If $i <= UBound($ac)-1 Then $vc = Number($ac[$i])
        If $vn > $vc Then Return True
        If $vn < $vc Then Return False
    Next
    Return False
EndFunc

Func _SelfUpdate($sUrl)
    If Not @Compiled Then
        MsgBox(64, _Lang("TITLE_INFO"), _Lang("MSG_UPDATE_EXE_ONLY"))
        Return
    EndIf
    _Log(_Lang("STATUS_DOWNLOADING_UPDATE") & " " & $sUrl, True)
    Local $sTempExe = @TempDir & "\HyLang_Update.exe"
    
    HttpSetUserAgent("Hytale-Toolkit-Client")
    GUICtrlSetState($progressBar, $GUI_SHOW)
    Local $hDownload = InetGet($sUrl, $sTempExe, 1, 1)
    Do
        Sleep(50)
        Local $dInfo = InetGetInfo($hDownload)
        If $dInfo[1] > 0 Then GUICtrlSetData($progressBar, Int(($dInfo[0] / $dInfo[1]) * 100))
    Until InetGetInfo($hDownload, 2)
    Local $iError = InetGetInfo($hDownload, 4)
    InetClose($hDownload)
    GUICtrlSetState($progressBar, $GUI_HIDE)

    If FileExists($sTempExe) And FileGetSize($sTempExe) > 0 And $iError == 0 Then
        _Log(_Lang("STATUS_UPDATE_DOWNLOADING"), True)
        Local $sBat = @TempDir & "\update_HyLang.bat"
        Local $hFile = FileOpen($sBat, 2)
        FileWriteLine($hFile, "@echo off")
        FileWriteLine($hFile, "timeout /t 2 /nobreak > NUL")
        FileWriteLine($hFile, 'move /y "' & $sTempExe & '" "' & @ScriptFullPath & '"')
        FileWriteLine($hFile, 'start "" "' & @ScriptFullPath & '"')
        FileWriteLine($hFile, 'del "%~f0"')
        FileClose($hFile)
        Run($sBat, "", @SW_HIDE)
        Exit
    Else
        MsgBox(16, _Lang("MSG_ERROR"), _Lang("MSG_DOWNLOAD_FAIL"))
    EndIf
EndFunc

Func _IsValidHytalePath($sPath)
    If $sPath == "" Then Return False
    If FileExists($sPath & "\Hytale.exe") Then Return True
    If FileExists($sPath & "\HytaleClient.exe") Then Return True
    If FileExists($sPath & "\Client\Data") Then Return True
    
    ; Rychlá kontrola běžných podadresářů
    If FileExists($sPath & "\app\HytaleClient.exe") Then Return True
    If FileExists($sPath & "\game\HytaleClient.exe") Then Return True
    
    ; Rekurzivní hledání (pokud je struktura jiná)
    Local $aFiles = _FileListToArrayRec($sPath, "HytaleClient.exe;Hytale.exe", 1, 1, 0, 1)
    If IsArray($aFiles) Then Return True
    
    Return False
EndFunc

Func _DetectPaths($sRoot)
    _Log(_Lang("LOG_DETECTING_STRUCTURE") & " " & $sRoot)
    
    ; Reset na výchozí cesty (pro případ, že se nic nenajde)
    $RelShared = "\install\release\package\game\latest\Client\Data\Shared"
    $RelAssetsZip = "\install\release\package\game\latest\Assets.zip"
    $RelAssetsDir = "\install\release\package\game\latest\Assets"

    If $sRoot == "" Or Not FileExists($sRoot) Then Return

    ; 1. Hledání složky Shared (obsahující Language/Fonts)
    Local $aFolders = _FileListToArrayRec($sRoot, "Shared", 2, 1, 0, 1)
    If IsArray($aFolders) Then
        For $i = 1 To $aFolders[0]
            Local $sRel = "\" & $aFolders[$i]
            ; Ověření, zda složka obsahuje očekávaná data (Language nebo Fonts)
            If FileExists($sRoot & $sRel & "\Language") Or FileExists($sRoot & $sRel & "\Fonts") Then
                $RelShared = $sRel
                _Log(_Lang("LOG_SHARED_FOUND") & " " & $RelShared)
                ExitLoop
            EndIf
        Next
    EndIf

    ; 2. Hledání Assets.zip
    Local $aFiles = _FileListToArrayRec($sRoot, "Assets.zip", 1, 1, 0, 1)
    If IsArray($aFiles) Then
        $RelAssetsZip = "\" & $aFiles[1]
        $RelAssetsDir = StringTrimRight($RelAssetsZip, 4)
        _Log(_Lang("LOG_ASSETS_FOUND") & " " & $RelAssetsZip)
    Else
        ; FIX: Pokud Assets.zip nenalezen, zkusíme najít zálohu (pokud byl aplikován Force Fix)
        $aFiles = _FileListToArrayRec($sRoot, "Assets.zip.backup", 1, 1, 0, 1)
        If IsArray($aFiles) Then
            $RelAssetsZip = "\" & StringTrimRight($aFiles[1], 7) ; Odstranit .backup
            $RelAssetsDir = StringTrimRight($RelAssetsZip, 4)
            _Log(_Lang("LOG_ASSETS_BACKUP_FOUND") & " " & $RelAssetsZip)
        EndIf
    EndIf
EndFunc

Func _UpdateUIState()
    If $g_HytalePath <> "" Then
        If _IsValidHytalePath($g_HytalePath) Then
            GUICtrlSetState($btnInstall, $GUI_ENABLE)
            GUICtrlSetState($btnUninstall, $GUI_ENABLE)
            
            Local $bInstalled = False
            ; Kontrola podle uloženého jazyka
            If $g_InstalledLang <> "" And FileExists($g_HytalePath & $RelShared & "\Language\" & $g_InstalledLang) Then
                $bInstalled = True
            ElseIf FileExists($g_HytalePath & $RelShared & "\Language\cs-CZ") Then
                ; Zpětná kompatibilita pro HyLang
                $g_InstalledLang = "cs-CZ"
                $bInstalled = True
            EndIf

            If $bInstalled Then
                GUICtrlSetData($btnInstall, _Lang("BTN_UPDATE"))
                GUICtrlSetData($lblStatus, StringFormat(_Lang("STATUS_INSTALLED"), $g_InstalledLang))
                If Not $g_bUpdateWarningShown Then
                    MsgBox(48, _Lang("MENU_WARNING"), _Lang("MSG_WARNING_TEXT"))
                    $g_bUpdateWarningShown = True
                EndIf
            Else
                GUICtrlSetData($btnInstall, _Lang("BTN_INSTALL"))
                GUICtrlSetData($lblStatus, _Lang("STATUS_PATH_OK"))
                $g_bUpdateWarningShown = False
            EndIf
        Else
            GUICtrlSetState($btnInstall, $GUI_DISABLE)
            GUICtrlSetState($btnUninstall, $GUI_DISABLE)
            GUICtrlSetData($lblStatus, _Lang("STATUS_NO_GAME"))
        EndIf
    Else
        GUICtrlSetState($btnInstall, $GUI_DISABLE)
        GUICtrlSetState($btnUninstall, $GUI_DISABLE)
        GUICtrlSetData($lblStatus, _Lang("STATUS_SELECT_PATH"))
    EndIf
EndFunc

Func _SetDarkTitleBar($hWnd)
    Local $tInput = DllStructCreate("int")
    DllStructSetData($tInput, 1, 1)
    ; 20 = DWMWA_USE_IMMERSIVE_DARK_MODE (Win 10 2004 / Win 11)
    DllCall("dwmapi.dll", "long", "DwmSetWindowAttribute", "hwnd", $hWnd, "dword", 20, "struct*", $tInput, "dword", 4)
    ; 19 = DWMWA_USE_IMMERSIVE_DARK_MODE (Older Win 10)
    DllCall("dwmapi.dll", "long", "DwmSetWindowAttribute", "hwnd", $hWnd, "dword", 19, "struct*", $tInput, "dword", 4)
EndFunc

Func _ToggleMenu()
    $g_bMenuVisible = Not $g_bMenuVisible
    Local $state = $g_bMenuVisible ? $GUI_SHOW : $GUI_HIDE
    GUICtrlSetState($mFile, $state)
    GUICtrlSetState($mView, $state)
    GUICtrlSetState($mHelp, $state)
    DllCall("user32.dll", "int", "DrawMenuBar", "hwnd", $hGUI)
EndFunc

Func WM_SYSCOMMAND($hWnd, $Msg, $wParam, $lParam)
    Local $iID = BitAND($wParam, 0xFFF0)
    If $iID = 0xF100 Then ; SC_KEYMENU
        If $lParam = 0 Then ; ALT key alone
            $g_bAltMenuIntent = True
            Return 0 ; Block default processing
        EndIf
    EndIf
    Return $GUI_RUNDEFMSG
EndFunc

Func WM_SYSKEYUP($hWnd, $Msg, $wParam, $lParam)
    If $wParam = 18 Then ; VK_MENU (ALT)
        If $g_bAltMenuIntent Then
            _ToggleMenu()
            $g_bAltMenuIntent = False
        ElseIf Not $g_bMenuVisible Then
            _ToggleMenu()
        EndIf
    EndIf
    Return $GUI_RUNDEFMSG
EndFunc

Func WM_GETMINMAXINFO($hWnd, $Msg, $wParam, $lParam)
    Local $tMINMAXINFO = DllStructCreate("int;int;int;int;int;int;int;int;int;int", $lParam)
    DllStructSetData($tMINMAXINFO, 7, 500) ; Min X
    DllStructSetData($tMINMAXINFO, 8, 320) ; Min Y
    Return 0
EndFunc

; --- JAZYKOVÉ FUNKCE ---

Func _InitLang()
    ; Formát: KEY, CZ, EN, DE, UA, JP, PIRATE, PL, SK, FR, CZ_PIRATE
    Local $aData[][] = [ _
        ["TITLE", "HyLang Installer", "HyLang Installer", "HyLang Installer", "HyLang Installer", "HyLang Installer", "HyLang Installer", "HyLang Installer", "HyLang Installer", "HyLang Installer", "HyLang Installer"], _
        ["MENU_FILE", "Soubor", "File", "Datei", "Файл", "ファイル", "Scroll", "Plik", "Súbor", "Fichier", "Svitek"], _
        ["MENU_REFRESH", "Obnovit", "Refresh", "Aktualisieren", "Оновити", "更新", "Reload", "Odśwież", "Obnoviť", "Actualiser", "Přeleštit dalekohled"], _
        ["MENU_EXIT", "Konec", "Exit", "Beenden", "Вихід", "終了", "Abandon Ship", "Wyjdź", "Koniec", "Quitter", "Opustit loď"], _
        ["MENU_VIEW", "Zobrazit", "View", "Ansicht", "Вигляд", "表示", "Spyglass", "Widok", "Zobraziť", "Affichage", "Rozhledna"], _
        ["MENU_VIEW_INST", "Instalace", "Installation", "Installation", "Інсталяція", "インストール", "Boarding", "Instalacja", "Inštalácia", "Installation", "Nalodění"], _
        ["MENU_VIEW_BACK", "Zálohy", "Backups", "Backups", "Резервні копії", "バックアップ", "Buried Treasure", "Kopie zapasowe", "Zálohy", "Sauvegardes", "Zakopaný poklad"], _
        ["MENU_VIEW_SETT", "Nastavení", "Settings", "Einstellungen", "Налаштування", "設定", "Ship's Wheel", "Ustawienia", "Nastavenia", "Paramètres", "Kormidlo"], _
        ["MENU_LANG", "Jazyk", "Language", "Sprache", "Мова", "言語", "Tongue", "Język", "Jazyk", "Langue", "Hantýrka"], _
        ["MENU_HELP", "Nápověda", "Help", "Hilfe", "Довідка", "ヘルプ", "SOS", "Pomoc", "Pomoc", "Aide", "Volání o pomoc"], _
        ["MENU_GUIDE", "Návod k použití", "User Guide", "Benutzerhandbuch", "Посібник користувача", "ユーザーガイド", "Treasure Map", "Instrukcja obsługi", "Návod na použitie", "Guide d'utilisation", "Mapa k pokladu"], _
        ["MENU_WARNING", "Důležité varování", "Important Warning", "Wichtige Warnung", "Важливе попередження", "重要な警告", "Dead Man's Warning", "Ważne ostrzeżenie", "Dôležité varovanie", "Avertissement important", "Varování mrtvého muže"], _
        ["MENU_ABOUT", "O programu", "About", "Über", "Про програму", "アプリについて", "The Crew", "O programie", "O programe", "À propos", "Posádka"], _
        ["LBL_PROJECT_ID", "CurseForge ID Projektu:", "CurseForge Project ID:", "CurseForge Projekt-ID:", "ID проекту CurseForge:", "CurseForge プロジェクトID:", "CurseForge Map ID:", "ID projektu CurseForge:", "ID projektu CurseForge:", "ID du projet CurseForge :", "ID mapy pokladu:"], _
        ["LOADING", "Načítám...", "Loading...", "Laden...", "Завантаження...", "読み込み中...", "Hoisting sails...", "Ładowanie...", "Načítavam...", "Chargement...", "Vytahuji kotvu..."], _
        ["BTN_INSTALL", "INSTALOVAT", "INSTALL", "INSTALLIEREN", "ВСТАНОВИТИ", "インストール", "PLUNDER", "ZAINSTALUJ", "INŠTALOVAŤ", "INSTALLER", "VYPLENIT"], _
        ["BTN_INSTALL_LOCAL", "Instalovat ze souboru...", "Install from file...", "Aus Datei installieren...", "Встановити з файлу...", "ファイルからインストール...", "Install from stash...", "Zainstaluj z pliku...", "Inštalovať zo súboru...", "Installer depuis un fichier...", "Použít vlastní mapu..."], _
        ["BTN_UPDATE", "AKTUALIZOVAT", "UPDATE", "AKTUALISIEREN", "ОНОВИТИ", "更新", "POLISH", "AKTUALIZUJ", "AKTUALIZOVAŤ", "METTRE À JOUR", "VYDRHNOUT PALUBU"], _
        ["BTN_UNINSTALL", "Odinstalovat", "Uninstall", "Deinstallieren", "Видалити", "アンインストール", "Walk the Plank", "Odinstaluj", "Odinštalovať", "Désinstaller", "HODIT ŽRALOKŮM"], _
        ["CB_FORCE_FIX", "Aktivovat Force Fix (přepsat Assets)", "Enable Force Fix (overwrite Assets)", "Force Fix aktivieren", "Увімкнути Force Fix (перезаписати Assets)", "Force Fix を有効化 (Assets を上書き)", "Force Fix (Scrub the deck)", "Włącz Force Fix (nadpisz Assets)", "Aktivovať Force Fix (prepísať Assets)", "Activer Force Fix (écraser Assets)", "Vynutit opravu (Vydrhnout palubu)"], _
        ["LBL_BACKUP_SELECT", "Vyberte zálohu k obnovení:", "Select backup to restore:", "Backup zum Wiederherstellen wählen:", "Виберіть резервну копію для відновлення:", "復元するバックアップを選択:", "Pick yer loot to restore:", "Wybierz kopię do przywrócenia:", "Vyberte zálohu na obnovenie:", "Choisir une sauvegarde à restaurer :", "Vyber poklad k vykopání:"], _
        ["BTN_RESTORE", "Obnovit", "Restore", "Wiederherstellen", "Відновити", "復元", "Dig Up", "Przywróć", "Obnoviť", "Restaurer", "Vykopat"], _
        ["BTN_BACKUP_NOW", "Vytvořit manuální zálohu", "Create manual backup", "Manuelles Backup erstellen", "Створити резервну копію вручну", "手動バックアップを作成", "Stash Loot Now", "Utwórz ręczną kopię", "Vytvoriť manuálnu zálohu", "Créer une sauvegarde manuelle", "Zakopat poklad"], _
        ["BTN_OPEN_BACKUPS", "Složka záloh", "Backups folder", "Backup-Ordner", "Папка резервных копій", "バックアップフォルダ", "Treasure Chest", "Folder kopii", "Priečinok záloh", "Dossier de sauvegardes", "Truhla s pokladem"], _
        ["CB_AUTO_BACKUP", "Automaticky zálohovat před instalací", "Auto-backup before install", "Auto-Backup vor Installation", "Автоматичне резервне копіювання перед установкою", "インストール前に自動バックアップ", "Auto-stash before raiding", "Automatyczna kopia przed instalacją", "Automaticky zálohovať pred inštaláciou", "Sauvegarde auto avant installation", "Automaticky zakopat před nájezdem"], _
        ["LBL_GAME_PATH", "Cesta ke hře:", "Game path:", "Spielpfad:", "Шлях до гри:", "ゲームのパス:", "Chart to the game:", "Ścieżka do gry:", "Cesta k hre:", "Chemin du jeu :", "Kurz k lodi:"], _
        ["BTN_SAVE_SETTINGS", "Uložit nastavení", "Save settings", "Einstellungen speichern", "Зберегти налаштування", "設定を保存", "Save Chart", "Zapisz ustawienia", "Uložiť nastavenia", "Enregistrer les paramètres", "Zapsat do deníku"], _
        ["BTN_EXPORT", "Export", "Export", "Export", "Експорт", "エクスポート", "Export Booty", "Eksport", "Export", "Exporter", "Propašovat mapu"], _
        ["BTN_IMPORT", "Import", "Import", "Import", "Імпорт", "インポート", "Import Booty", "Import", "Import", "Importer", "Ukrást mapu"], _
        ["BTN_CHECK_UPDATE", "Zkontrolovat aktualizaci", "Check for updates", "Nach Updates suchen", "Перевірити оновлення", "更新を確認", "Check for new ships", "Sprawdź aktualizacje", "Skontrolovať aktualizáciu", "Vérifier les mises à jour", "Vyhlížet novou loď"], _
        ["STATUS_READY", "Status: Připraven", "Status: Ready", "Status: Bereit", "Статус: Готовий", "ステータス: 準備完了", "Status: Ready to sail", "Status: Gotowy", "Status: Pripravený", "Statut : Prêt", "Status: Připraven k vyplutí"], _
        ["STATUS_INSTALLED", "Status: Nainstalováno: %s", "Status: Installed: %s", "Status: Installiert: %s", "Статус: Встановлено: %s", "ステータス: インストール済み: %s", "Status: Loot secured: %s", "Status: Zainstalowano: %s", "Status: Nainštalované: %s", "Statut : Installé : %s", "Status: Kořist na palubě: %s"], _
        ["STATUS_PATH_OK", "Status: Připraven (Cesta OK)", "Status: Ready (Path OK)", "Status: Bereit (Pfad OK)", "Статус: Готовий (Шлях OK)", "ステータス: 準備完了 (パス OK)", "Status: Ready (Course set)", "Status: Gotowy (Ścieżka OK)", "Status: Pripravený (Cesta OK)", "Statut : Prêt (Chemin OK)", "Status: Připraven (Kurz nastaven)"], _
        ["STATUS_NO_GAME", "Status: Cesta nastavena (Varování: Hra nenalezena)", "Status: Path set (Warning: Game not found)", "Status: Pfad gesetzt (Spiel nicht gefunden)", "Статус: Шлях встановлено (Попередження: Гру не знайдено)", "ステータス: パス設定済み (警告: ゲームが見つかりません)", "Status: Course set (Warning: No ship found)", "Status: Ścieżka ustawiona (Ostrzeżenie: Nie znaleziono gry)", "Status: Cesta nastavená (Varovanie: Hra nenájdená)", "Statut : Chemin défini (Attention : Jeu introuvable)", "Status: Kurz nastaven (Varování: Žádná loď na obzoru)"], _
        ["STATUS_SELECT_PATH", "Status: Vyberte cestu ke hře...", "Status: Select game path...", "Status: Spielpfad wählen...", "Статус: Виберіть шлях до гри...", "ステータス: ゲームのパスを選択してください...", "Status: Set yer course...", "Status: Wybierz ścieżkę do gry...", "Status: Vyberte cestu k hre...", "Statut : Sélectionnez le chemin du jeu...", "Status: Nastav kurz, kapitáne..."], _
        ["MSG_WARNING_TEXT", "POZOR: Pokud vyjde nová aktualizace hry Hytale, hra se NEBUDE moci aktualizovat, dokud je nainstalována čeština!" & @CRLF & @CRLF & "Před aktualizací hry musíte češtinu ODINSTALOVAT." & @CRLF & "Po aktualizaci hry ji můžete znovu nainstalovat.", "WARNING: If a new Hytale update is released, the game will NOT update while the translation is installed!" & @CRLF & @CRLF & "You MUST uninstall the translation before updating the game.", "WARNUNG: Wenn ein neues Hytale-Update veröffentlicht wird, wird das Spiel NICHT aktualisiert, solange die Übersetzung installiert ist!", "УВАГА: Якщо вийде нове оновлення Hytale, гра НЕ оновиться, поки встановлено переклад!" & @CRLF & @CRLF & "Перед оновленням гри ви ПОВИННІ видалити переклад.", "警告: Hytaleの新しいアップデートがリリースされた場合、翻訳がインストールされている間はゲームが更新されません！" & @CRLF & @CRLF & "ゲームを更新する前に、翻訳をアンインストールする必要があります。", "AHOY: If a new Hytale update be comin', the game won't update while the translation be installed!" & @CRLF & @CRLF & "Ye MUST walk the plank with the translation before updatin' the game.", "UWAGA: Jeśli wyjdzie nowa aktualizacja Hytale, gra NIE zaktualizuje się, dopóki zainstalowane jest spolszczenie! Przed aktualizacją gry musisz ODINSTALOWAĆ spolszczenie.", "POZOR: Ak vyjde nová aktualizácia hry Hytale, hra sa NEBUDE môcť aktualizovať, kým je nainštalovaná čeština! Pred aktualizáciou hry musíte češtinu ODINŠTALOVAŤ.", "ATTENTION : Si une mise à jour de Hytale sort, le jeu NE SE METTRA PAS à jour tant que la traduction est installée ! Vous DEVEZ désinstaller la traduction avant de mettre à jour le jeu.", "AHOJ: Pokud se blíží nová Hytale aktualizace, hra se nehne z místa, dokud je na palubě čeština!" & @CRLF & @CRLF & "Musíš češtinu HODIT ŽRALOKŮM před aktualizací hry."], _
        ["MSG_ABOUT_TEXT", "Tento program slouží k instalaci jazyků do hry Hytale." & @CRLF & "Pro zobrazení/skrytí menu stiskněte ALT.", "This tool installs languages for Hytale." & @CRLF & "Press ALT to toggle menu.", "Dieses Tool installiert Sprachen für Hytale.", "Ця програма встановлює мови для Hytale." & @CRLF & "Натисніть ALT, щоб перемкнути меню.", "このツールはHytaleに言語をインストールします。" & @CRLF & "ALTを押してメニューを切り替えます。", "This tool installs tongues for Hytale." & @CRLF & "Press ALT to toggle the map.", "To narzędzie instaluje języki do Hytale. Naciśnij ALT, aby przełączyć menu.", "Tento program slúži na inštaláciu jazykov do hry Hytale. Pre zobrazenie/skrytie menu stlačte ALT.", "Cet outil installe des langues pour Hytale. Appuyez sur ALT pour basculer le menu.", "Tento nástroj instaluje jazyky do Hytale." & @CRLF & "Zmáčkni ALT pro zobrazení mapy."], _
        ["MSG_GUIDE_TEXT", "=== NÁVOD / GUIDE ===" & @CRLF & "1. Vyberte verzi a klikněte INSTALOVAT." & @CRLF & "2. Před aktualizací hry ODINSTALUJTE češtinu!", "=== GUIDE ===" & @CRLF & "1. Select version and click INSTALL." & @CRLF & "2. Uninstall translation before updating the game!", "=== ANLEITUNG ===" & @CRLF & "1. Version wählen und INSTALLIEREN." & @CRLF & "2. Übersetzung vor Spiel-Update deinstallieren!", "=== ПОСІБНИК ===" & @CRLF & "1. Виберіть версію та натисніть ВСТАНОВИТИ." & @CRLF & "2. Видаліть переклад перед оновленням гри!", "=== ガイド ===" & @CRLF & "1. バージョンを選択してインストールをクリックします。" & @CRLF & "2. ゲームを更新する前に翻訳をアンインストールしてください！", "=== CODE ===" & @CRLF & "1. Pick yer poison and click PLUNDER." & @CRLF & "2. Scuttle the translation before updatin' the game!", "=== INSTRUKCJA ===" & @CRLF & "1. Wybierz wersję i kliknij ZAINSTALUJ." & @CRLF & "2. ODINSTALUJ tłumaczenie przed aktualizacją gry!", "=== NÁVOD ===" & @CRLF & "1. Vyberte verziu a kliknite INŠTALOVAŤ." & @CRLF & "2. Pred aktualizáciou hry ODINŠTALUJTE češtinu!", "=== GUIDE ===" & @CRLF & "1. Sélectionnez la version et cliquez sur INSTALLER." & @CRLF & "2. Désinstallez la traduction avant de mettre à jour le jeu !", "=== KODEX ===" & @CRLF & "1. Vyber kořist a klikni VYPLENIT." & @CRLF & "2. Pošli češtinu po prkně před aktualizací hry!"], _
        ["API_ERROR", "Chyba API!", "API Error!", "API Fehler!", "Помилка API!", "API エラー!", "API Error! Blimey!", "Błąd API!", "Chyba API!", "Erreur API !", "Chyba API! U všech mořských ďasů!"], _
        ["NO_VERSIONS", "Žádné verze", "No versions", "Keine Versionen", "Немає версій", "バージョンなし", "No loot found", "Brak wersji", "Žiadne verzie", "Aucune version", "Žádná kořist"], _
        ["PARSE_ERROR", "Chyba parsování", "Parse error", "Parse Fehler", "Помилка аналізу", "解析エラー", "Parse Error! Arrr!", "Błąd parsowania", "Chyba parsovania", "Erreur d'analyse", "Chyba čtení mapy! Arrr!"], _
        ["MSG_ERROR", "Chyba", "Error", "Fehler", "Помилка", "エラー", "Blimey!", "Błąd", "Chyba", "Erreur", "U všech tresek!"], _
        ["MSG_SELECT_VERSION", "Vyberte verzi češtiny.", "Select translation version.", "Übersetzungsversion wählen.", "Виберіть версію перекладу.", "翻訳バージョンを選択してください。", "Pick yer translation version.", "Wybierz wersję tłumaczenia.", "Vyberte verziu prekladu.", "Sélectionnez la version de traduction.", "Vyber verzi kořisti."], _
        ["MSG_PATH", "Cesta", "Path", "Pfad", "Шлях", "パス", "Course", "Ścieżka", "Cesta", "Chemin", "Kurz"], _
        ["MSG_SET_PATH", "Nejprve nastavte cestu ke hře.", "Set game path first.", "Zuerst Spielpfad setzen.", "Спочатку встановіть шлях до гри.", "最初にゲームのパスを設定してください。", "Set yer course first.", "Najpierw ustaw ścieżkę do gry.", "Najprv nastavte cestu k hre.", "Définissez d'abord le chemin du jeu.", "Nejdřív nastav kurz, ty suchozemská kryso."], _
        ["MSG_INVALID_PATH", "Zvolená složka neobsahuje platnou instalaci hry Hytale!", "Selected folder does not contain valid Hytale installation!", "Ungültige Hytale Installation!", "Вибрана папка не містить дійсної інсталяції Hytale!", "選択されたフォルダには有効なHytaleインストールが含まれていません！", "That ain't no Hytale ship!", "Wybrany folder nie zawiera poprawnej instalacji Hytale!", "Zvolený priečinok neobsahuje platnú inštaláciu hry Hytale!", "Le dossier sélectionné ne contient pas d'installation valide de Hytale !", "To není žádná Hytale loď!"], _
        ["MSG_CLOSE_GAME", "Před instalací vypněte Hytale!", "Close Hytale before installation!", "Hytale vor Installation schließen!", "Закрийте Hytale перед установкою!", "インストール前にHytaleを閉じてください！", "Close Hytale before boarding!", "Zamknij Hytale przed instalacją!", "Pred inštaláciou vypnite Hytale!", "Fermez Hytale avant l'installation !", "Zatáhni plachty Hytalu před naloděním!"], _
        ["MSG_DOWNLOAD_FAIL", "Stažení selhalo.", "Download failed.", "Download fehlgeschlagen.", "Завантаження не вдалося.", "ダウンロードに失敗しました。", "Download failed. The kraken got it.", "Pobieranie nie powiodło się.", "Sťahovanie zlyhalo.", "Échec du téléchargement.", "Stažení selhalo. Kraken to sežral."], _
        ["MSG_UNZIP_FAIL", "Rozbalení archivu selhalo.", "Unzip failed.", "Entpacken fehlgeschlagen.", "Не вдалося розпакувати.", "解凍に失敗しました。", "Unzip failed. Rusty lock.", "Rozpakowywanie nie powiodło się.", "Rozbalenie zlyhalo.", "Échec de la décompression.", "Rozbalení selhalo. Zrezlý zámek."], _
        ["MSG_STRUCT_FAIL", "Stažený archiv má neznámou strukturu (chybí složka Shared).", "Unknown archive structure (Shared folder missing).", "Unbekannte Archivstruktur.", "Невідома структура архіву (відсутня папка Shared).", "不明なアーカイブ構造（Sharedフォルダが見つかりません）。", "Unknown map structure (Shared folder missing).", "Nieznana struktura archiwum (brak folderu Shared).", "Stiahnutý archív má neznámu štruktúru (chýba priečinok Shared).", "Structure d'archive inconnue (dossier Shared manquant).", "Neznámá mapa (chybí složka Shared)."], _
        ["MSG_COPY_FAIL", "Kopírování selhalo.", "Copy failed.", "Kopieren fehlgeschlagen.", "Копіювання не вдалося.", "コピーに失敗しました。", "Copy failed. Dropped it in the sea.", "Kopiowanie nie powiodło się.", "Kopírovanie zlyhalo.", "Échec de la copie.", "Kopírování selhalo. Spadlo to do moře."], _
        ["MSG_DONE", "Hotovo", "Done", "Fertig", "Готово", "完了", "Aye!", "Gotowe", "Hotovo", "Terminé", "Aye!"], _
        ["MSG_INSTALL_DONE", "Instalace dokončena.", "Installation complete.", "Installation abgeschlossen.", "Інсталяція завершена.", "インストールが完了しました。", "Boarding complete.", "Instalacja zakończona.", "Inštalácia dokončená.", "Installation terminée.", "Nalodění dokončeno."], _
        ["MSG_CONFIRM_UNINSTALL", "Opravdu odinstalovat?", "Really uninstall?", "Wirklich deinstallieren?", "Дійсно видалити?", "本当にアンインストールしますか？", "Really walk the plank?", "Czy na pewno odinstalować?", "Naozaj odinštalovať?", "Vraiment désinstaller ?", "Opravdu hodit žralokům?"], _
        ["MSG_UNINSTALL_DONE", "Odinstalováno.", "Uninstalled.", "Deinstalliert.", "Видалено.", "アンインストールしました。", "Scuttled.", "Odinstalowano.", "Odinštalované.", "Désinstallé.", "Posláno ke dnu."], _
        ["NO_BACKUPS", "Žádné zálohy", "No backups", "Keine Backups", "Немає резервних копій", "バックアップなし", "No buried treasure", "Brak kopii zapasowych", "Žiadne zálohy", "Aucune sauvegarde", "Žádný zakopaný poklad"], _
        ["MSG_RESTORE_DONE", "Obnoveno.", "Restored.", "Wiederhergestellt.", "Відновити", "復元しました。", "Dug up.", "Przywrócono.", "Obnovené.", "Restauré.", "Vykopáno."], _
        ["MSG_SELECT_ROOT", "Vyber root složku Hytale", "Select Hytale root folder", "Hytale Root-Ordner wählen", "Виберіть кореневу папку Hytale", "Hytaleのルートフォルダを選択", "Select Hytale home port", "Wybierz folder główny Hytale", "Vyberte koreňový priečinok Hytale", "Sélectionnez le dossier racine Hytale", "Vyber domovský přístav Hytale"], _
        ["MSG_IMPORT_DONE", "Nastavení importováno. Aplikace se restartuje.", "Settings imported. App will restart.", "Einstellungen importiert. App startet neu.", "Налаштування імпортовано. Програма перезапуститься.", "設定がインポートされました。アプリが再起動します。", "Chart imported. Relaunching ship.", "Ustawienia zaimportowane. Aplikacja uruchomi się ponownie.", "Nastavenia importované. Aplikácia sa reštartuje.", "Paramètres importés. L'application va redémarrer.", "Mapa ukradena. Restartuji loď."], _
        ["MSG_NEW_VERSION", "Nová verze:", "New version:", "Neue Version:", "Нова версія:", "新しいバージョン:", "New ship spotted:", "Nowa wersja:", "Nová verzia:", "Nouvelle version :", "Nová loď na obzoru:"], _
        ["MSG_UPDATE_QUESTION", "Chcete ji stáhnout a nainstalovat?", "Download and install?", "Herunterladen und installieren?", "Завантажити та встановити?", "ダウンロードしてインストールしますか？", "Board and plunder?", "Pobrać i zainstalować?", "Chcete ju stiahnuť a nainštalovať?", "Télécharger et installer ?", "Přepadnout a nalodit?"], _
        ["MSG_VERSION_OK", "Máte nejnovější verzi.", "You have the latest version.", "Sie haben die neueste Version.", "У вас остання версія.", "最新バージョンを使用しています。", "Ye have the finest ship.", "Masz najnowszą wersję.", "Máte najnovšiu verziu.", "Vous avez la dernière version.", "Máš tu nejlepší loď."], _
        ["STATUS_DOWNLOADING", "Stahuji balíček...", "Downloading package...", "Paket wird heruntergeladen...", "Завантаження пакету...", "パッケージをダウンロード中...", "Hauling loot aboard...", "Pobieranie pakietu...", "Sťahovanie balíčka...", "Téléchargement du paquet...", "Stahuju kontraband..."], _
        ["STATUS_UNZIPPING", "Rozbaluji soubory...", "Unzipping files...", "Dateien entpacken...", "Розпакування файлів...", "ファイルを解凍中...", "Opening crates...", "Rozpakowywanie plików...", "Rozbaľovanie súborov...", "Décompression des fichiers...", "Páčím bedny..."], _
        ["STATUS_SEARCHING_DATA", "Hledám data v archivu...", "Searching data in archive...", "Suche Daten im Archiv...", "Пошук даних в архіві...", "アーカイブ内のデータを検索中...", "Searching for booty...", "Szukanie danych w archiwum...", "Hľadám dáta v archíve...", "Recherche de données dans l'archive...", "Prohledávám kořist..."], _
        ["STATUS_INSTALLING", "Instaluji do", "Installing to", "Installieren nach", "Встановлення в", "インストール先", "Stashing in", "Instalowanie w", "Inštalácia do", "Installation dans", "Ukládám do"], _
        ["STATUS_FORCE_FIX", "Aplikuji Force Fix...", "Applying Force Fix...", "Force Fix anwenden...", "Застосування Force Fix...", "Force Fix を適用中...", "Scrubbing the deck...", "Stosowanie Force Fix...", "Aplikujem Force Fix...", "Application de Force Fix...", "Drhnu palubu..."], _
        ["STATUS_UNINSTALLING", "Spouštím odinstalaci...", "Starting uninstallation...", "Deinstallation starten...", "Початок видалення...", "アンインストールを開始中...", "Preparing to scuttle...", "Rozpoczynanie odinstalowywania...", "Spúšťam odinštaláciu...", "Démarrage de la désinstallation...", "Zahajuji likvidaci..."], _
        ["STATUS_REMOVING", "Odstraňuji", "Removing", "Entfernen", "Видалення", "削除中", "Throwing overboard", "Usuwanie", "Odstraňujem", "Suppression", "Házím přes palubu"], _
        ["MSG_GITHUB_ERROR", "Nelze kontaktovat GitHub.", "Cannot contact GitHub.", "GitHub kann nicht kontaktiert werden.", "Не вдалося зв'язатися з GitHub.", "GitHubに接続できません。", "Cannot hail GitHub ship.", "Nie można połączyć się z GitHub.", "Nedá sa kontaktovať GitHub.", "Impossible de contacter GitHub.", "Nelze se dovolat na GitHub."], _
        ["MSG_UPDATE_EXE_ONLY", "Aktualizace funguje pouze v kompilované verzi (.exe).", "Update works only in compiled .exe version.", "Update funktioniert nur in der kompilierten .exe-Version.", "Оновлення працює тільки в скомпільованій версії (.exe).", "アップデートはコンパイルされた.exeバージョンでのみ機能します。", "Update only works on a proper ship (.exe).", "Aktualizacja działa tylko w wersji skompilowanej (.exe).", "Aktualizácia funguje iba v skompilovanej verzii (.exe).", "La mise à jour ne fonctionne que dans la version compilée (.exe).", "Aktualizace maká jen v .exe verzi, kapitáne."], _
        ["TITLE_IMPORT", "Import", "Import", "Import", "Імпорт", "インポート", "Import Booty", "Import", "Import", "Importer", "Ukrást mapu"], _
        ["BTN_LOG", "Log", "Log", "Log", "Лог", "ログ", "Log", "Log", "Log", "Journal", "Deník"], _
        ["TITLE_INFO", "Info", "Info", "Info", "Інфо", "情報", "Info", "Info", "Info", "Info", "Info"], _
        ["STATUS_SETTINGS_SAVED", "Nastavení uloženo.", "Settings saved.", "Einstellungen gespeichert.", "Налаштування збережено.", "設定が保存されました。", "Chart saved.", "Ustawienia zapisane.", "Nastavenia uložené.", "Paramètres enregistrés.", "Zapsáno do deníku."], _
        ["STATUS_CHECKING_UPDATES", "Kontrola aktualizací na GitHubu...", "Checking for updates on GitHub...", "Suche nach Updates auf GitHub...", "Перевірка оновлень на GitHub...", "GitHubで更新を確認中...", "Spying for new ships on GitHub...", "Sprawdzanie aktualizacji na GitHub...", "Kontrola aktualizácií na GitHube...", "Vérification des mises à jour sur GitHub...", "Vyhlížím novou loď na GitHubu..."], _
        ["STATUS_VERSION_OK", "Verze je aktuální.", "Version is up to date.", "Version ist aktuell.", "Версія актуальна.", "バージョンは最新です。", "Ship is shipshape.", "Wersja jest aktualna.", "Verzia je aktuálna.", "La version est à jour.", "Loď je v cajku."], _
        ["STATUS_UPDATE_DOWNLOADING", "Aktualizace stažena. Restartuji...", "Update downloaded. Restarting...", "Update heruntergeladen. Neustart...", "Оновлення завантажено. Перезапуск...", "更新がダウンロードされました。再起動中...", "New ship acquired. Relaunching...", "Aktualizacja pobrana. Restartowanie...", "Aktualizácia stiahnutá. Reštartujem...", "Mise à jour téléchargée. Redémarrage...", "Nová loď připravena. Přesedáme..."], _
        ["STATUS_RESTORE_DONE", "Obnova dokončena.", "Restore complete.", "Wiederherstellung abgeschlossen.", "Відновлення завершено.", "復元が完了しました。", "Digging complete.", "Przywracanie zakończone.", "Obnova dokončená.", "Restauration terminée.", "Vykopávání dokončeno."], _
        ["STATUS_CREATING_BACKUP", "Vytvářím zálohu:", "Creating backup:", "Erstelle Backup:", "Створення резервної копії:", "バックアップを作成中:", "Burying treasure:", "Tworzenie kopii:", "Vytváram zálohu:", "Création de la sauvegarde :", "Zakopávám poklad:"], _
        ["STATUS_RESTORING_BACKUP", "Obnovuji zálohu:", "Restoring backup:", "Stelle Backup wieder her:", "Відновлення резервної копії:", "バックアップを復元中:", "Digging up treasure:", "Przywracanie kopii:", "Obnovujem zálohu:", "Restauration de la sauvegarde :", "Vykopávám poklad:"], _
        ["STATUS_PATH_CHANGED", "Cesta změněna uživatelem:", "Path changed by user:", "Pfad vom Benutzer geändert:", "Шлях змінено користувачем:", "ユーザーによってパスが変更されました:", "Course changed by captain:", "Ścieżka zmieniona przez użytkownika:", "Cesta zmenená používateľom:", "Chemin modifié par l'utilisateur :", "Kapitán změnil kurz:"], _
        ["STATUS_DOWNLOADING_UPDATE", "Stahuji aktualizaci z:", "Downloading update from:", "Lade Update herunter von:", "Завантаження оновлення з:", "アップデートをダウンロード中:", "Looting update from:", "Pobieranie aktualizacji z:", "Sťahujem aktualizáciu z:", "Téléchargement de la mise à jour depuis :", "Kradu novou loď z:"], _
        ["STATUS_AUTO_PATH", "Automaticky detekována cesta:", "Automatically detected path:", "Automatisch erkannter Pfad:", "Автоматично виявлений шлях:", "自動検出されたパス:", "Course plotted automatically:", "Automatycznie wykryta ścieżka:", "Automaticky zistená cesta:", "Chemin détecté automatiquement :", "Kurz nastaven automaticky:"], _
        ["LOG_DETECTING_STRUCTURE", "Spouštím detekci struktury složek v:", "Detecting folder structure in:", "Erkenne Ordnerstruktur in:", "Виявлення структури папок у:", "フォルダ構造を検出中:", "Scouting the area in:", "Wykrywanie struktury folderów w:", "Zisťujem štruktúru priečinkov v:", "Détection de la structure des dossiers dans :", "Prohledávám oblast v:"], _
        ["LOG_SHARED_FOUND", "Detekována složka Shared:", "Detected Shared folder:", "Shared-Ordner erkannt:", "Виявлено папку Shared:", "Sharedフォルダを検出:", "Shared loot found:", "Wykryto folder Shared:", "Zistený priečinok Shared:", "Dossier Shared détecté :", "Nalezena sdílená kořist:"], _
        ["LOG_ASSETS_FOUND", "Detekován Assets.zip:", "Detected Assets.zip:", "Assets.zip erkannt:", "Виявлено Assets.zip:", "Assets.zipを検出:", "Assets.zip spotted:", "Wykryto Assets.zip:", "Zistený Assets.zip:", "Assets.zip détecté :", "Nalezen Assets.zip:"], _
        ["LOG_ASSETS_BACKUP_FOUND", "Detekován Assets.zip (záloha):", "Detected Assets.zip (backup):", "Assets.zip (Backup) erkannt:", "Виявлено Assets.zip (резервна копія):", "Assets.zip (バックアップ) を検出:", "Assets.zip (buried) spotted:", "Wykryto Assets.zip (kopia):", "Zistený Assets.zip (záloha):", "Assets.zip (sauvegarde) détecté :", "Nalezen Assets.zip (zakopaný):"], _
        ["LOG_START_INSTALL", "Spouštím proces instalace:", "Starting installation process:", "Starte Installationsprozess:", "Початок процесу встановлення:", "インストールプロセスを開始:", "Starting the raid:", "Rozpoczynanie instalacji:", "Spúšťam proces inštalácie:", "Démarrage du processus d'installation :", "Zahajuji nájezd:"], _
        ["LOG_DEBUG_URL", "DEBUG: URL ke stažení:", "DEBUG: Download URL:", "DEBUG: Download-URL:", "DEBUG: URL завантаження:", "DEBUG: ダウンロードURL:", "DEBUG: Map coordinates:", "DEBUG: URL pobierania:", "DEBUG: URL na stiahnutie:", "DEBUG : URL de téléchargement :", "DEBUG: Souřadnice pokladu:"], _
        ["LOG_DEBUG_DOWNLOADED", "DEBUG: Staženo %s bytů.", "DEBUG: Downloaded %s bytes.", "DEBUG: %s Bytes heruntergeladen.", "DEBUG: Завантажено %s байт.", "DEBUG: %s バイトダウンロードしました。", "DEBUG: Hauled %s bytes.", "DEBUG: Pobrano %s bajtów.", "DEBUG: Stiahnuté %s bajtov.", "DEBUG : %s octets téléchargés.", "DEBUG: Ukradeno %s bytů."], _
        ["LOG_DEBUG_UNZIPPED", "DEBUG: Rozbaleno úspěšně.", "DEBUG: Unzipped successfully.", "DEBUG: Erfolgreich entpackt.", "DEBUG: Успішно розпаковано.", "DEBUG: 解凍に成功しました。", "DEBUG: Crates opened.", "DEBUG: Rozpakowano pomyślnie.", "DEBUG: Úspešne rozbalené.", "DEBUG : Décompressé avec succès.", "DEBUG: Bedny vypáčeny."], _
        ["LOG_LANG_DETECTED", "Detekován jazyk:", "Detected language:", "Sprache erkannt:", "Виявлено мову:", "言語を検出:", "Tongue spotted:", "Wykryto język:", "Zistený jazyk:", "Langue détectée :", "Rozpoznána hantýrka:"], _
        ["LOG_LANG_REMOVED", "Odstraněn jazyk:", "Removed language:", "Sprache entfernt:", "Видалено мову:", "言語を削除:", "Tongue cut out:", "Usunięto język:", "Odstránený jazyk:", "Langue supprimée :", "Vyříznutý jazyk:"], _
        ["LOG_LOCAL_FILE", "Vybrán lokální soubor:", "Selected local file:", "Lokale Datei ausgewählt:", "Вибрано локальний файл:", "ローカルファイルを選択:", "Local stash selected:", "Wybrano plik lokalny:", "Vybraný lokálny súbor:", "Fichier local sélectionné :", "Vybrána vlastní mapa:"], _
        ["LOG_API_FAIL", "CHYBA: Nepodařilo se získat data z CurseForge API.", "ERROR: Failed to get data from CurseForge API.", "FEHLER: Daten von CurseForge API konnten nicht abgerufen werden.", "ПОМИЛКА: Не вдалося отримати дані з CurseForge API.", "エラー: CurseForge APIからデータを取得できませんでした。", "ERROR: CurseForge API parley failed.", "BŁĄD: Nie udało się pobrać danych z API CurseForge.", "CHYBA: Nepodarilo sa získať dáta z CurseForge API.", "ERREUR : Impossible de récupérer les données de l'API CurseForge.", "CHYBA: CurseForge API neodpovídá."] _
    ]
    $g_LangData = $aData
EndFunc

Func _Lang($sKey)
    Local $iCol = 1 ; CZ
    If $g_CurrentLang = "EN" Then $iCol = 2
    If $g_CurrentLang = "DE" Then $iCol = 3
    If $g_CurrentLang = "UA" Then $iCol = 4
    If $g_CurrentLang = "JP" Then $iCol = 5
    If $g_CurrentLang = "PIRATE" Then $iCol = 6
    If $g_CurrentLang == "PL" Then $iCol = 7
    If $g_CurrentLang == "SK" Then $iCol = 8
    If $g_CurrentLang == "FR" Then $iCol = 9
    If $g_CurrentLang == "CZ_PIRATE" Then $iCol = 10
    
    Local $iIndex = _ArraySearch($g_LangData, $sKey)
    If $iIndex <> -1 Then Return $g_LangData[$iIndex][$iCol]
    Return "MISSING:" & $sKey
EndFunc

Func _SetLang($sLang)
    $g_CurrentLang = $sLang
    _SaveConfig()
    _UpdateGUILanguage()
EndFunc

Func _UpdateGUILanguage()
    GUICtrlSetData($lblTitle, _Lang("TITLE"))
    GUICtrlSetData($mFile, _Lang("MENU_FILE"))
    GUICtrlSetData($miRefresh, _Lang("MENU_REFRESH"))
    GUICtrlSetData($miExit, _Lang("MENU_EXIT"))
    GUICtrlSetData($mView, _Lang("MENU_VIEW"))
    GUICtrlSetData($miViewInst, _Lang("MENU_VIEW_INST"))
    GUICtrlSetData($miViewBack, _Lang("MENU_VIEW_BACK"))
    GUICtrlSetData($miViewSett, _Lang("MENU_VIEW_SETT"))
    GUICtrlSetData($mLang, _Lang("MENU_LANG"))
    GUICtrlSetData($mHelp, _Lang("MENU_HELP"))
    GUICtrlSetData($miGuide, _Lang("MENU_GUIDE"))
    GUICtrlSetData($miWarning, _Lang("MENU_WARNING"))
    GUICtrlSetData($miAbout, _Lang("MENU_ABOUT"))
    
    GUICtrlSetData($lblProjectID, _Lang("LBL_PROJECT_ID"))
    GUICtrlSetData($btnInstall, _Lang("BTN_INSTALL"))
    GUICtrlSetData($btnInstallLocal, _Lang("BTN_INSTALL_LOCAL"))
    GUICtrlSetData($btnUninstall, _Lang("BTN_UNINSTALL"))
    GUICtrlSetData($cbForceFix, " " & _Lang("CB_FORCE_FIX"))
    GUICtrlSetData($lblBackupTitle, _Lang("LBL_BACKUP_SELECT"))
    GUICtrlSetData($btnRestore, _Lang("BTN_RESTORE"))
    GUICtrlSetData($btnBackupNow, _Lang("BTN_BACKUP_NOW"))
    GUICtrlSetData($btnOpenBackups, "📂 " & _Lang("BTN_OPEN_BACKUPS"))
    GUICtrlSetData($cbSetAutoBackup, " " & _Lang("CB_AUTO_BACKUP"))
    GUICtrlSetData($lblPath, _Lang("LBL_GAME_PATH"))
    GUICtrlSetData($btnSaveSettings, _Lang("BTN_SAVE_SETTINGS"))
    GUICtrlSetData($btnExportConfig, _Lang("BTN_EXPORT"))
    GUICtrlSetData($btnImportConfig, _Lang("BTN_IMPORT"))
    GUICtrlSetData($btnCheckUpdate, _Lang("BTN_CHECK_UPDATE"))
    GUICtrlSetData($btnOpenLog, _Lang("BTN_LOG"))
    
    ; Checkmarky v menu
    GUICtrlSetState($miLangCZ, $GUI_UNCHECKED)
    GUICtrlSetState($miLangEN, $GUI_UNCHECKED)
    GUICtrlSetState($miLangDE, $GUI_UNCHECKED)
    GUICtrlSetState($miLangUA, $GUI_UNCHECKED)
    GUICtrlSetState($miLangJP, $GUI_UNCHECKED)
    GUICtrlSetState($miLangPIRATE, $GUI_UNCHECKED)
    GUICtrlSetState($miLangPL, $GUI_UNCHECKED)
    GUICtrlSetState($miLangSK, $GUI_UNCHECKED)
    GUICtrlSetState($miLangFR, $GUI_UNCHECKED)
    GUICtrlSetState($miLangCZPIRATE, $GUI_UNCHECKED)
    If $g_CurrentLang == "CZ" Then GUICtrlSetState($miLangCZ, $GUI_CHECKED)
    If $g_CurrentLang == "EN" Then GUICtrlSetState($miLangEN, $GUI_CHECKED)
    If $g_CurrentLang == "DE" Then GUICtrlSetState($miLangDE, $GUI_CHECKED)
    If $g_CurrentLang == "UA" Then GUICtrlSetState($miLangUA, $GUI_CHECKED)
    If $g_CurrentLang == "JP" Then GUICtrlSetState($miLangJP, $GUI_CHECKED)
    If $g_CurrentLang == "PIRATE" Then GUICtrlSetState($miLangPIRATE, $GUI_CHECKED)
    If $g_CurrentLang == "PL" Then GUICtrlSetState($miLangPL, $GUI_CHECKED)
    If $g_CurrentLang == "SK" Then GUICtrlSetState($miLangSK, $GUI_CHECKED)
    If $g_CurrentLang == "FR" Then GUICtrlSetState($miLangFR, $GUI_CHECKED)
    If $g_CurrentLang == "CZ_PIRATE" Then GUICtrlSetState($miLangCZPIRATE, $GUI_CHECKED)
    
    _UpdateUIState() ; Aktualizuje dynamické texty (Instalovat/Aktualizovat, Status)
EndFunc