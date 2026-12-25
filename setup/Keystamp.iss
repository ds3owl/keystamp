; Keystamp installer (Inno Setup 6). Build it with build-setup.ps1, which makes the files in dist\Keystamp first.
; Per-user install, no administrator rights. The program goes to %LOCALAPPDATA%\Programs\Keystamp.
; Saved text and settings in %LOCALAPPDATA%\Keystamp are kept on uninstall.

#ifndef AppVersion
  #error AppVersion is not set. Use build-setup.ps1.
#endif
#ifndef BundleDir
  #define BundleDir "..\dist\Keystamp"
#endif
; The test build (tests\setup_test.py) sets the next three, and TestStartupDir and TestDataDir, so it never touches a real install.
#ifndef AppName
  #define AppName "Keystamp"
#endif
#ifndef AppGuid
  #define AppGuid "EB1D3F6E-BED0-4743-9565-18288845AF10"
#endif
#ifndef OutputName
  #define OutputName "Keystamp-Setup-" + AppVersion
#endif
#if AppName != "Keystamp"
  #ifndef TestStartupDir
    #error A build under another name needs TestStartupDir.
  #endif
  #ifndef TestDataDir
    #error A build under another name needs TestDataDir.
  #endif
#endif

[Setup]
AppId={{{#AppGuid}}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion}
AppPublisher=ds3owl
AppPublisherURL=https://ds3owl.github.io/keystamp/
AppSupportURL=https://github.com/ds3owl/keystamp/issues
VersionInfoVersion={#AppVersion}
DefaultDirName={localappdata}\Programs\{#AppName}
DisableDirPage=yes
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
OutputDir=..\dist
OutputBaseFilename={#OutputName}
SetupIconFile=..\Keystamp.ico
UninstallDisplayIcon={app}\Keystamp.ico
UninstallDisplayName={#AppName}
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.17763
CloseApplications=no
ShowLanguageDialog=auto

[Languages]
Name: "en"; MessagesFile: "compiler:Default.isl"
Name: "ko"; MessagesFile: "compiler:Languages\Korean.isl"

[CustomMessages]
en.CannotStop=Keystamp is running and Setup could not close it, or its program file is in use. Exit Keystamp from its tray icon, then run Setup again.
ko.CannotStop=실행 중인 Keystamp를 끝내지 못했거나 프로그램 파일이 사용 중입니다. 트레이 아이콘에서 Keystamp를 끝낸 뒤 설치를 다시 실행해 주세요.

[Files]
Source: "{#BundleDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
; Keystamp.exe is the AutoHotkey program and carries the AutoHotkey icon, so the shortcut names Keystamp's own icon.
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\Keystamp.exe"; IconFilename: "{app}\Keystamp.ico"

[Run]
Filename: "{app}\Keystamp.exe"; Description: "{cm:LaunchProgram,{#AppName}}"; Flags: nowait postinstall skipifsilent
; A silent update (winget upgrade) stops Keystamp. Start it again in the background, paused if it was paused (/resume).
Filename: "{app}\Keystamp.exe"; Parameters: """{app}\Keystamp.ahk"" /background /resume"; Flags: nowait; Check: RelaunchQuietly

[Code]
var
  WasRunning: Boolean;  // Setup stopped a running Keystamp
  RunDir: String;       // the folder it ran from
  Installed: Boolean;   // the new files are in place

function StartupDir: String;
begin
#ifdef TestStartupDir
  Result := '{#TestStartupDir}';
#else
  Result := ExpandConstant('{userstartup}');
#endif
end;

function SettingsFile: String;
begin
#ifdef TestDataDir
  Result := '{#TestDataDir}\settings.ini';
#else
  Result := ExpandConstant('{localappdata}\Keystamp\settings.ini');
#endif
end;

// How many Keystamp processes run from this folder. With Stop, it ends them.
// A copy that runs from another folder is left alone.
function CopiesIn(Dir: String; Stop: Boolean): Integer;
var
  Locator, Service, List, Item: Variant;
  I: Integer;
  Exe: String;
begin
  Result := 0;
  Exe := AddBackslash(Dir) + 'Keystamp.exe';
  try
    Locator := CreateOleObject('WbemScripting.SWbemLocator');
    Service := Locator.ConnectServer('.', 'root\cimv2');
    List := Service.ExecQuery('SELECT * FROM Win32_Process WHERE Name = ''Keystamp.exe''');
    for I := 0 to List.Count - 1 do begin
      Item := List.ItemIndex(I);
      if (not VarIsNull(Item.ExecutablePath)) and (CompareText(Item.ExecutablePath, Exe) = 0) then begin
        Result := Result + 1;
        if Stop then
          Item.Terminate();
      end;
    end;
  except
  end;
end;

// Ends the copies that run from this folder. False when one still runs after 5 seconds.
function StopCopies(Dir: String): Boolean;
var
  I: Integer;
begin
  Result := True;
  if CopiesIn(Dir, True) = 0 then
    Exit;
  for I := 1 to 50 do begin
    if CopiesIn(Dir, False) = 0 then begin
      WasRunning := True;
      RunDir := Dir;
      Exit;
    end;
    Sleep(100);
  end;
  Result := False;
end;

// True when the file can be written, or is not there. The file of a running program cannot be written, so this also finds
// a copy that Setup cannot see or stop because it runs as administrator. A virus scanner may hold the file for a moment.
function CanWrite(FileName: String): Boolean;
var
  Stream: TFileStream;
  I: Integer;
begin
  Result := not FileExists(FileName);
  for I := 1 to 20 do begin
    if Result then
      Exit;
    try
      Stream := TFileStream.Create(FileName, fmOpenReadWrite or fmShareDenyNone);
      Stream.Free;
      Result := True;
    except
      Sleep(250);
    end;
  end;
end;

// The folder of the last install, or '' when there is none. With /DIR= the new folder can be another one.
function PreviousDir: String;
begin
  Result := '';
  RegQueryStringValue(HKCU, 'Software\Microsoft\Windows\CurrentVersion\Uninstall\{{#AppGuid}}_is1', 'Inno Setup: App Path', Result);
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  App, Previous: String;
  Stopped: Boolean;
begin
  App := ExpandConstant('{app}');
  Previous := PreviousDir;
  Stopped := True;
  if (Previous <> '') and (CompareText(Previous, App) <> 0) then
    Stopped := StopCopies(Previous);
  if not StopCopies(App) then
    Stopped := False;
  if Stopped and CanWrite(AddBackslash(App) + 'Keystamp.exe') then
    Result := ''
  else
    Result := CustomMessage('CannotStop');
end;

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if CurStep = ssPostInstall then
    Installed := True;
end;

// Setup starts Keystamp again by itself only when Setup has normal rights. In "winget upgrade" from an administrator
// terminal Setup is elevated from the start, and Keystamp would be too. Inno Setup cannot lower the rights there: the
// runasoriginaluser flag and ExecAsOriginalUser have an effect only when Setup elevated itself, not when it was launched
// from an elevated process (see runasoriginaluser in the help). So Keystamp stays off until the user opens it or signs in again.
function MayRelaunch: Boolean;
begin
  Result := WasRunning and not IsAdmin;
end;

function RelaunchQuietly: Boolean;
begin
  Result := WizardSilent and MayRelaunch;
end;

// When the update was cancelled or failed after Keystamp was stopped, start the copy that is still there.
procedure DeinitializeSetup;
var
  Exe, ScriptFile, Params: String;
  Script: AnsiString;
  Code: Integer;
begin
  if Installed or not MayRelaunch then
    Exit;
  Exe := AddBackslash(RunDir) + 'Keystamp.exe';
  ScriptFile := AddBackslash(RunDir) + 'Keystamp.ahk';
  if not FileExists(Exe) or not LoadStringFromFile(ScriptFile, Script) then
    Exit;
  Params := '"' + ScriptFile + '" /background';
  // This can be the old version. 0.1.0 does not know /resume and would take it for the name of a settings folder.
  if Pos('/resume', Script) > 0 then
    Params := Params + ' /resume';
  Exec(Exe, Params, RunDir, SW_SHOWNORMAL, ewNoWait, Code);
end;

// Like Pos, but not case-sensitive. Lowercase cannot be used for this: it changes letters that the ANSI code page lacks.
function Has(Part, Text: String): Boolean;
var
  I: Integer;
begin
  Result := True;
  for I := 1 to Length(Text) - Length(Part) + 1 do
    if CompareText(Copy(Text, I, Length(Part)), Part) = 0 then
      Exit;
  Result := False;
end;

// True when a shortcut points into this folder. It reads the .lnk file itself, because WScript.Shell gives the target in
// the ANSI code page and so misses a folder whose name has other letters.
// The link that Keystamp makes has the path of Keystamp.ahk in its arguments, which a .lnk file keeps as UTF-16: two bytes
// a letter, starting at an even or an odd byte. A link made by hand may have only the target, which is kept in the ANSI
// code page, and also as UTF-16 when the ANSI code page cannot hold it.
function LinkPointsHere(LinkFile: String): Boolean;
var
  Stream: TFileStream;
  Bytes: AnsiString;
  Text, App: String;
  First: Integer;
begin
  Result := False;
  if not LoadStringFromFile(LinkFile, Bytes) then
    Exit;
  App := AddBackslash(ExpandConstant('{app}'));
  Stream := TFileStream.Create(LinkFile, fmOpenRead or fmShareDenyNone);
  try
    for First := 0 to 1 do begin
      Stream.Position := First;
      SetLength(Text, (Stream.Size - First) div 2);
      Stream.ReadBuffer(Text, Length(Text) * 2);
      if Has('\Keystamp.ahk', Text) then begin
        Result := Has(App + 'Keystamp.ahk', Text);
        Exit;
      end;
      if Has(App + 'Keystamp.exe', Text) then begin
        Result := True;
        Exit;
      end;
    end;
  finally
    Stream.Free;
  end;
  Text := Bytes;
  Result := Has(App + 'Keystamp.exe', Text);
end;

// Keystamp makes its own shortcut in the Startup folder. Remove it only when it points into this folder.
// The AutoStart setting goes with it. With AutoStart=1 and no shortcut, the next install would think that the user had
// deleted the shortcut and would turn start at sign-in off. Without the setting it turns it on, as on the first run.
procedure RemoveStartLink;
var
  Path: String;
begin
  Path := StartupDir + '\Keystamp.lnk';
  if LinkPointsHere(Path) and DeleteFile(Path) and FileExists(SettingsFile) then
    DeleteIniEntry('General', 'AutoStart', SettingsFile);
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  if CurUninstallStep = usUninstall then begin
    StopCopies(ExpandConstant('{app}'));
    RemoveStartLink;
  end;
end;
