; Installer per Windows di FTC Simulator BIOBUZZ (Inno Setup 6).
; Non si compila a mano: usare crea_setup.ps1, che passa versione ed exe esportato.
;
; - All'inizio chiede "solo per me" (predefinito) o "per tutti gli utenti".
;   Solo per me: %LOCALAPPDATA%\Programs, non serve essere amministratori (nei PC della scuola di
;   solito non lo si e') e il gioco si aggiorna da solo.
;   Per tutti: Program Files, serve la password di amministratore; gli aggiornamenti si installano
;   col setup nuovo (il gioco apre la pagina della release, non puo' scrivere in Program Files).
;   Gli aggiornamenti tengono la scelta fatta la prima volta (UsePreviousPrivileges).
; - Menu Start, icona sul desktop (facoltativa), voce in "App installate" con disinstallazione.
; - Impostazioni, comandi e classifica stanno in AppData\Roaming\Godot: la disinstallazione li lascia.
; - Aggiornamento dal gioco: il gioco rinomina il suo exe in ".old", avvia questo setup con
;   /VERYSILENT /AVVIA=1 e si chiude. Il setup scrive il nuovo exe e riapre il gioco. Se il setup
;   non va a buon fine rimette l'exe di prima (DeinitializeSetup).

#ifndef Versione
  #error Manca la versione: usare crea_setup.ps1
#endif
#ifndef Exe
  #error Manca l'exe esportato: usare crea_setup.ps1
#endif

#define Nome "FTC Simulator BIOBUZZ"
#define NomeExe "FTCSimulator.exe"

[Setup]
AppId={{DB0C03E5-52B9-48C4-8EF8-425469DF5820}
AppName={#Nome}
AppVersion={#Versione}
AppVerName={#Nome} {#Versione}
AppPublisher=Andrea Parolini
AppPublisherURL=https://github.com/IncludePetrol/ftcsimulator
AppSupportURL=https://github.com/IncludePetrol/ftcsimulator#readme
AppUpdatesURL=https://github.com/IncludePetrol/ftcsimulator/releases
AppCopyright=(c) 2026 Andrea Parolini
VersionInfoVersion={#Versione}
VersionInfoDescription={#Nome} - installazione
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog commandline
UsePreviousPrivileges=yes
DefaultDirName={autopf}\{#Nome}
DisableProgramGroupPage=yes
DisableDirPage=auto
DisableReadyPage=yes
UsePreviousAppDir=yes
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
SetupIconFile=..\icon.ico
UninstallDisplayIcon={app}\{#NomeExe}
UninstallDisplayName={#Nome}
WizardStyle=modern
ShowLanguageDialog=no
Compression=lzma2/max
SolidCompression=yes
CloseApplications=yes
RestartApplications=no
OutputBaseFilename=FTCSimulator_Setup

[Languages]
Name: "italiano"; MessagesFile: "compiler:Languages\Italian.isl"

[Tasks]
Name: "desktop"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "{#Exe}"; DestDir: "{app}"; DestName: "{#NomeExe}"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\{#Nome}"; Filename: "{app}\{#NomeExe}"
Name: "{autodesktop}\{#Nome}"; Filename: "{app}\{#NomeExe}"; Tasks: desktop

[Run]
; installazione normale: casella "Avvia FTC Simulator" alla fine
Filename: "{app}\{#NomeExe}"; Description: "{cm:LaunchProgram,{#Nome}}"; Flags: nowait postinstall skipifsilent
; aggiornamento dal gioco (silenzioso): riapre il gioco da solo
Filename: "{app}\{#NomeExe}"; Flags: nowait; Check: DaRiavviare

[UninstallDelete]
; avanzi dell'aggiornamento automatico
Type: files; Name: "{app}\{#NomeExe}.old"
Type: files; Name: "{app}\{#NomeExe}.*.old"
Type: files; Name: "{app}\{#NomeExe}.new"

[Code]
function DaRiavviare: Boolean;
begin
  Result := WizardSilent and (ExpandConstant('{param:avvia|0}') = '1');
end;

// Se l'aggiornamento non e' andato a buon fine, rimette l'exe che il gioco aveva messo da parte.
procedure DeinitializeSetup;
var
  Cartella: String;
begin
  Cartella := ExpandConstant('{param:cartella|}');
  if (Cartella <> '') and not FileExists(Cartella + '\{#NomeExe}') and FileExists(Cartella + '\{#NomeExe}.old') then
    RenameFile(Cartella + '\{#NomeExe}.old', Cartella + '\{#NomeExe}');
end;
