; Keystamp installer (Inno Setup 6). Build it with build-setup.ps1, which makes the files in dist\Keystamp first.
; Per-user install, no administrator rights. The program goes to %LOCALAPPDATA%\Programs\Keystamp.
; Saved text and settings in %LOCALAPPDATA%\Keystamp are kept on uninstall.

#ifndef AppVersion
  #error AppVersion is not set. Use build-setup.ps1.
#endif
#ifndef BundleDir
  #define BundleDir "..\dist\Keystamp"
#endif
; The test build (tests\setup_test.py) sets the next four, so it never touches a real install.
#ifndef AppName
  #define AppName "Keystamp"
#endif
#ifndef AppGuid
  #define AppGuid "EB1D3F6E-BED0-4743-9565-18288845AF10"
#endif
#ifndef OutputName
  #define OutputName "Keystamp-Setup-" + AppVersion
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

[Files]
Source: "{#BundleDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
; Keystamp.exe is the AutoHotkey program and carries the AutoHotkey icon, so the shortcut names Keystamp's own icon.
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\Keystamp.exe"; IconFilename: "{app}\Keystamp.ico"

[Run]
Filename: "{app}\Keystamp.exe"; Description: "{cm:LaunchProgram,{#AppName}}"; Flags: nowait postinstall skipifsilent
; A silent update (winget upgrade) stops Keystamp. Start it again in the background, as it was.
Filename: "{app}\Keystamp.exe"; Parameters: """{app}\Keystamp.ahk"" /background"; Flags: nowait; Check: RelaunchQuietly

[Code]
var
  WasRunning: Boolean;

function StartupDir: String;
begin
#ifdef TestStartupDir
  Result := '{#TestStartupDir}';
#else
  Result := ExpandConstant('{userstartup}');
#endif
end;

// How many Keystamp processes run from this folder. With Stop, it ends them.
// A copy that runs from another folder (the zip edition) is left alone.
function ThisCopy(Stop: Boolean): Integer;
var
  Locator, Service, List, Item: Variant;
  I: Integer;
  Exe: String;
begin
  Result := 0;
  Exe := ExpandConstant('{app}\Keystamp.exe');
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

function StopThisCopy: Boolean;
var
  I: Integer;
begin
  Result := ThisCopy(True) > 0;
  if Result then
    for I := 1 to 50 do begin
      if ThisCopy(False) = 0 then
        Break;
      Sleep(100);
    end;
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  WasRunning := StopThisCopy;
  Result := '';
end;

function RelaunchQuietly: Boolean;
begin
  Result := WasRunning and WizardSilent;
end;

// Keystamp makes its own shortcut in the Startup folder. Remove it only when it points to this folder.
procedure RemoveStartLink;
var
  Shell, Link: Variant;
  Path: String;
begin
  Path := StartupDir + '\Keystamp.lnk';
  if not FileExists(Path) then
    Exit;
  try
    Shell := CreateOleObject('WScript.Shell');
    Link := Shell.CreateShortcut(Path);
    if CompareText(Link.TargetPath, ExpandConstant('{app}\Keystamp.exe')) = 0 then
      DeleteFile(Path);
  except
  end;
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  if CurUninstallStep = usUninstall then begin
    StopThisCopy;
    RemoveStartLink;
  end;
end;
