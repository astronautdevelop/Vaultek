; Vaultek - Inno Setup script
#define MyAppName "Vaultek"
#define MyAppVersion "1.0.0"
#define MyAppPublisher "Vaultek"
#define MyAppExeName "vaultek.exe"

[Setup]
AppId={{8F3A2B1C-4D5E-6F70-8A9B-0C1D2E3F4A5B}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher={#MyAppPublisher}
DefaultDirName={localappdata}\Programs\{#MyAppName}
DefaultGroupName={#MyAppName}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
OutputDir=installer_output
OutputBaseFilename=Vaultek_Setup_{#MyAppVersion}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
SetupIconFile=..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#MyAppExeName}
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
WizardImageFile=..\installer_assets\wizard_banner.png
WizardSmallImageFile=..\installer_assets\wizard_small_logo.png

[Languages]
Name: "italian"; MessagesFile: "compiler:Languages\Italian.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"
Name: "{group}\{cm:UninstallProgram,{#MyAppName}}"; Filename: "{uninstallexe}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "{cm:LaunchProgram,{#StringChange(MyAppName, '&', '&&')}}"; Flags: nowait postinstall skipifsilent

[Code]
procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  DataDir1: String;
  DataDir2: String;
  HasData: Boolean;
begin
  if CurUninstallStep = usPostUninstall then
  begin
    DataDir1 := ExpandConstant('{userappdata}\vaultek');
    DataDir2 := ExpandConstant('{userappdata}\Vaultek\Vaultek');

    HasData := DirExists(DataDir1) or DirExists(DataDir2);

    if HasData then
    begin
      if MsgBox(
        'Vuoi eliminare anche i dati dell''archivio (database, salt, profilo, immagini)?' + #13#10 + #13#10 +
        'Sì  = rimuovi ogni traccia. Alla prossima installazione l''app ripartirà pulita.' + #13#10 +
        'No = conserva i dati. Potrai reinstallare l''app e ritrovare l''archivio con la tua Master Password.',
        mbConfirmation, MB_YESNO) = IDYES then
      begin
        DelTree(DataDir1, True, True, True);
        DelTree(DataDir2, True, True, True);
      end;
    end;
  end;
end;