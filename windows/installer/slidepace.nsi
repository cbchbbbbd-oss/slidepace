; Trace for Windows (until the end of 2026 it was called SlidePace; the folders keep that name): one file that puts the app on this account. It asks for no administrator, and it never touches what was studied:
; the records live in %APPDATA%\SlidePace and stay there when the app is installed again or removed.
Unicode true
ManifestDPIAware true
ManifestSupportedOS all
SetCompressor /SOLID lzma
SetCompressorDictSize 64
RequestExecutionLevel user
!include MUI2.nsh
!include LogicLib.nsh
!include x64.nsh
!include WinVer.nsh
!include FileFunc.nsh
!addplugindir /x86-unicode "${PLUGINS}"

!define ID "io.github.slidepace.windows"
!define GONE "Software\Microsoft\Windows\CurrentVersion\Uninstall\SlidePace"
Name "Trace"
Caption "Trace"
BrandingText " "
OutFile "${OUT}"
InstallDir "$LOCALAPPDATA\Programs\SlidePace"
InstallDirRegKey HKCU "Software\SlidePace" "InstallLocation"
ShowInstDetails nevershow
ShowUninstDetails nevershow
AutoCloseWindow true
VIProductVersion "${VERSION}.0"
VIAddVersionKey "ProductName" "Trace"
VIAddVersionKey "FileDescription" "Trace"
VIAddVersionKey "CompanyName" "Trace"
VIAddVersionKey "LegalCopyright" "Trace"
VIAddVersionKey "FileVersion" "${VERSION}"
VIAddVersionKey "ProductVersion" "${VERSION}"

!define MUI_ICON "${ICONS}/icon.ico"
!define MUI_UNICON "${ICONS}/icon.ico"
!define MUI_WELCOMEFINISHPAGE_BITMAP "${SIDE}"
!define MUI_WELCOMEFINISHPAGE_BITMAP_STRETCH AspectFitHeight
!define MUI_UNWELCOMEFINISHPAGE_BITMAP "${SIDE}"
!define MUI_UNWELCOMEFINISHPAGE_BITMAP_STRETCH AspectFitHeight
!define MUI_HEADERIMAGE
!define MUI_HEADERIMAGE_BITMAP "${HEAD}"
!define MUI_HEADERIMAGE_BITMAP_STRETCH AspectFitHeight
!define MUI_HEADERIMAGE_UNBITMAP "${HEAD}"
!define MUI_HEADERIMAGE_UNBITMAP_STRETCH AspectFitHeight
!define MUI_HEADERIMAGE_RIGHT

; Whoever has SlidePace already has said yes before: the new version asks nothing, takes the place of the old one and opens.
Var Again

!define MUI_WELCOMEPAGE_TITLE "$(HELLO)"
!define MUI_WELCOMEPAGE_TEXT "$(HELLOTEXT)"
!define MUI_PAGE_CUSTOMFUNCTION_PRE NotAgain
!define MUI_PAGE_CUSTOMFUNCTION_SHOW HelloShow
!insertmacro MUI_PAGE_WELCOME
!define MUI_PAGE_HEADER_TEXT "$(WORK)"
!define MUI_PAGE_HEADER_SUBTEXT "$(WORKTEXT)"
!insertmacro MUI_PAGE_INSTFILES
!define MUI_FINISHPAGE_TITLE "$(DONE)"
!define MUI_FINISHPAGE_TEXT "$(DONETEXT)"
!define MUI_FINISHPAGE_BUTTON "$(CLOSE)"
!define MUI_FINISHPAGE_CANCEL_ENABLED
!define MUI_FINISHPAGE_RUN
!define MUI_FINISHPAGE_RUN_TEXT "$(OPENIT)"
!define MUI_FINISHPAGE_RUN_FUNCTION OpenIt
!define MUI_PAGE_CUSTOMFUNCTION_PRE NotAgain
!insertmacro MUI_PAGE_FINISH

!define MUI_WELCOMEPAGE_TITLE "$(BYE)"
!define MUI_WELCOMEPAGE_TEXT "$(BYETEXT)"
!define MUI_PAGE_CUSTOMFUNCTION_SHOW un.ByeShow
!insertmacro MUI_UNPAGE_WELCOME
!define MUI_PAGE_HEADER_TEXT "$(BYEWORK)"
!define MUI_PAGE_HEADER_SUBTEXT "$(WORKTEXT)"
!insertmacro MUI_UNPAGE_INSTFILES

!insertmacro MUI_LANGUAGE "English"
!insertmacro MUI_LANGUAGE "Arabic"
LangString HELLO ${LANG_ENGLISH} "Trace for your laptop"
LangString HELLO ${LANG_ARABIC} "Trace للابتوب"
LangString HELLOTEXT ${LANG_ENGLISH} "Version ${VERSION}$\r$\n$\r$\nIt is ready in about a minute, for this account only, so Windows asks for no administrator.$\r$\n$\r$\nIf Trace is already here, the new version takes its place and everything you studied stays."
LangString HELLOTEXT ${LANG_ARABIC} "النسخة ${VERSION}$\r$\n$\r$\nيجهز خلال دقيقة تقريبًا، لهذا الحساب فقط، ولا يطلب ويندوز صلاحية المسؤول.$\r$\n$\r$\nإذا كان Trace موجودًا من قبل، تحل النسخة الجديدة مكانه ويبقى كل ما ذاكرته كما هو."
LangString GO ${LANG_ENGLISH} "Install"
LangString GO ${LANG_ARABIC} "ثبّت"
LangString WORK ${LANG_ENGLISH} "Installing Trace"
LangString WORK ${LANG_ARABIC} "جارٍ التثبيت"
LangString WORKTEXT ${LANG_ENGLISH} "This takes a moment."
LangString WORKTEXT ${LANG_ARABIC} "لحظات فقط."
LangString DONE ${LANG_ENGLISH} "Trace is ready"
LangString DONE ${LANG_ARABIC} "Trace جاهز"
LangString DONETEXT ${LANG_ENGLISH} "You find it on the desktop and in the Start menu."
LangString DONETEXT ${LANG_ARABIC} "تجده على سطح المكتب وفي قائمة ابدأ."
LangString OPENIT ${LANG_ENGLISH} "Open Trace now"
LangString OPENIT ${LANG_ARABIC} "افتح Trace الآن"
LangString CLOSE ${LANG_ENGLISH} "Finish"
LangString CLOSE ${LANG_ARABIC} "تم"
LangString BYE ${LANG_ENGLISH} "Remove Trace"
LangString BYE ${LANG_ARABIC} "إزالة Trace"
LangString BYETEXT ${LANG_ENGLISH} "Only the program goes. What you studied stays on this laptop, and it is there again when you install Trace another time."
LangString BYETEXT ${LANG_ARABIC} "يُزال البرنامج فقط. ما ذاكرته يبقى على هذا اللابتوب، وتجده كما هو إذا ثبّت Trace مرة أخرى."
LangString BYEGO ${LANG_ENGLISH} "Remove"
LangString BYEGO ${LANG_ARABIC} "أزل"
LangString BYEWORK ${LANG_ENGLISH} "Removing Trace"
LangString BYEWORK ${LANG_ARABIC} "جارٍ الإزالة"
LangString TOOOLD ${LANG_ENGLISH} "Trace needs Windows 10 or newer, 64-bit."
LangString TOOOLD ${LANG_ARABIC} "يحتاج Trace إلى ويندوز 10 أو أحدث، 64 بت."

Function .onInit
  ${IfNot} ${RunningX64}
  ${OrIfNot} ${AtLeastWin10}
    MessageBox MB_OK|MB_ICONINFORMATION "$(TOOOLD)" /SD IDOK
    Abort
  ${EndIf}
  ReadRegStr $0 HKCU "Software\SlidePace" "InstallLocation"
  ${If} $0 != ""
  ${AndIf} ${FileExists} "$0\SlidePace.exe"
    StrCpy $Again 1
  ${EndIf}
FunctionEnd
Function NotAgain
  ${If} $Again == 1
    Abort
  ${EndIf}
FunctionEnd
Function .onInstSuccess
  ${If} $Again == 1
  ${AndIfNot} ${Silent}
    Call OpenIt
  ${EndIf}
FunctionEnd
Function HelloShow
  GetDlgItem $0 $HWNDPARENT 1
  SendMessage $0 ${WM_SETTEXT} 0 "STR:$(GO)"
FunctionEnd
Function un.ByeShow
  GetDlgItem $0 $HWNDPARENT 1
  SendMessage $0 ${WM_SETTEXT} 0 "STR:$(BYEGO)"
FunctionEnd
Function OpenIt
  SetOutPath "$INSTDIR"
  Exec '"$INSTDIR\SlidePace.exe"'
FunctionEnd

; The running app is asked to close by itself (it keeps the clock of the session), and only after ten seconds it is closed from outside.
!macro ASKTOCLOSE un
Function ${un}AskToClose
  IfFileExists "$INSTDIR\SlidePace.exe" 0 done
  nsProcess::_FindProcess /NOUNLOAD "SlidePace.exe"
  Pop $0
  ${If} $0 <> 0
    Goto done
  ${EndIf}
  ExecWait '"$INSTDIR\SlidePace.exe" --quit'
  StrCpy $1 0
  ${Do}
    nsProcess::_FindProcess /NOUNLOAD "SlidePace.exe"
    Pop $0
    ${If} $0 <> 0
      ${ExitDo}
    ${EndIf}
    IntOp $1 $1 + 1
    ${If} $1 > 40
      nsProcess::_KillProcess /NOUNLOAD "SlidePace.exe"
      Pop $0
      Sleep 1200
      ${ExitDo}
    ${EndIf}
    Sleep 250
  ${Loop}
  Sleep 300
  done:
  nsProcess::_Unload
FunctionEnd
!macroend
!insertmacro ASKTOCLOSE ""
!insertmacro ASKTOCLOSE "un."

Section "SlidePace"
  SetShellVarContext current
  Call AskToClose
  ReadRegStr $R0 HKCU "Software\SlidePace" "InstallLocation"
  ; an older version of the program goes first, so nothing of it is left between the new files
  ${If} ${FileExists} "$INSTDIR\SlidePace.exe"
    RMDir /r "$INSTDIR\resources"
    RMDir /r "$INSTDIR\locales"
  ${EndIf}
  SetOverwrite on
  SetOutPath "$INSTDIR"
  File /r "${FILES}"
  WriteUninstaller "$INSTDIR\Uninstall SlidePace.exe"

  CreateDirectory "$SMPROGRAMS"
  CreateShortCut "$SMPROGRAMS\Trace.lnk" "$INSTDIR\SlidePace.exe" "" "$INSTDIR\SlidePace.exe" 0
  WinShell::SetLnkAUMI "$SMPROGRAMS\Trace.lnk" "${ID}"
  Delete "$SMPROGRAMS\SlidePace.lnk"
  ; the picture on the desktop comes once: whoever took it away does not get it again with every version
  ${If} $R0 == ""
  ${OrIf} ${FileExists} "$DESKTOP\SlidePace.lnk"
  ${OrIf} ${FileExists} "$DESKTOP\Trace.lnk"
    CreateShortCut "$DESKTOP\Trace.lnk" "$INSTDIR\SlidePace.exe" "" "$INSTDIR\SlidePace.exe" 0
    WinShell::SetLnkAUMI "$DESKTOP\Trace.lnk" "${ID}"
    Delete "$DESKTOP\SlidePace.lnk"
  ${EndIf}

  WriteRegStr HKCU "Software\SlidePace" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "${GONE}" "DisplayName" "Trace"
  WriteRegStr HKCU "${GONE}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "${GONE}" "Publisher" "Trace"
  WriteRegStr HKCU "${GONE}" "DisplayIcon" "$INSTDIR\SlidePace.exe,0"
  WriteRegStr HKCU "${GONE}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "${GONE}" "UninstallString" '"$INSTDIR\Uninstall SlidePace.exe"'
  WriteRegStr HKCU "${GONE}" "QuietUninstallString" '"$INSTDIR\Uninstall SlidePace.exe" /S'
  WriteRegDWORD HKCU "${GONE}" "NoModify" 1
  WriteRegDWORD HKCU "${GONE}" "NoRepair" 1
  ${GetSize} "$INSTDIR" "/S=0K" $0 $1 $2
  IntFmt $0 "0x%08X" $0
  WriteRegDWORD HKCU "${GONE}" "EstimatedSize" "$0"

  ; "Open with" offers SlidePace for lectures; which program opens them on a double click is not changed
  WriteRegStr HKCU "Software\Classes\Applications\SlidePace.exe" "FriendlyAppName" "Trace"
  WriteRegStr HKCU "Software\Classes\Applications\SlidePace.exe\shell\open\command" "" '"$INSTDIR\SlidePace.exe" "%1"'
  WriteRegStr HKCU "Software\Classes\Applications\SlidePace.exe\SupportedTypes" ".pdf" ""
  WriteRegStr HKCU "Software\Classes\Applications\SlidePace.exe\SupportedTypes" ".pptx" ""
  System::Call 'shell32::SHChangeNotify(i 0x08000000, i 0, p 0, p 0)'
SectionEnd

Section "Uninstall"
  SetShellVarContext current
  Call un.AskToClose
  Delete "$DESKTOP\Trace.lnk"
  WinShell::UninstShortcut "$SMPROGRAMS\Trace.lnk"
  Delete "$SMPROGRAMS\Trace.lnk"
  ; only the program's own folder, and only when it is one
  ${If} ${FileExists} "$INSTDIR\SlidePace.exe"
    SetOutPath "$TEMP"
    RMDir /r "$INSTDIR"
  ${EndIf}
  DeleteRegKey HKCU "${GONE}"
  DeleteRegKey HKCU "Software\SlidePace"
  DeleteRegKey HKCU "Software\Classes\Applications\SlidePace.exe"
  DeleteRegValue HKCU "Software\Microsoft\Windows\CurrentVersion\Run" "${ID}"
  DeleteRegValue HKCU "Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run" "${ID}"
  System::Call 'shell32::SHChangeNotify(i 0x08000000, i 0, p 0, p 0)'
SectionEnd
