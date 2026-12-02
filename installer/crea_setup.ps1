# Crea FTCSimulator_Setup.exe dall'exe esportato da Godot.
#   powershell -File installer\crea_setup.ps1
# Prende la versione da project.godot e l'exe da ..\build\v<versione>\FTCSimulator_Windows.exe;
# il setup finisce nella stessa cartella. -Exe e -Versione servono solo per le prove.
param([string]$Exe = "", [string]$Versione = "", [string]$Uscita = "")

$ErrorActionPreference = "Stop"
$progetto = Split-Path $PSScriptRoot -Parent
if ($Versione -eq "") {
    $riga = Select-String -Path (Join-Path $progetto "project.godot") -Pattern '^config/version="([^"]+)"'
    $Versione = $riga.Matches[0].Groups[1].Value
}
if ($Exe -eq "") { $Exe = Join-Path $progetto "..\build\v$Versione\FTCSimulator_Windows.exe" }
$Exe = (Resolve-Path $Exe).Path
if ($Uscita -eq "") { $Uscita = Split-Path $Exe -Parent }

$iscc = @("$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe", "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe", "$env:ProgramFiles\Inno Setup 6\ISCC.exe") |
    Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $iscc) { throw "Manca Inno Setup 6: winget install JRSoftware.InnoSetup" }

& $iscc /Q "/DVersione=$Versione" "/DExe=$Exe" "/O$Uscita" (Join-Path $PSScriptRoot "ftcsimulator.iss")
if ($LASTEXITCODE -ne 0) { throw "Inno Setup non e' riuscito a creare il setup" }
Write-Output "Creato $Uscita\FTCSimulator_Setup.exe (versione $Versione)"
