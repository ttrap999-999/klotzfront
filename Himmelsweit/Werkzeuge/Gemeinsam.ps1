# Wird von Einrichten.ps1 und Paket_bauen.ps1 benutzt.
$ErrorActionPreference = 'Stop'
$Projekt = Split-Path -Parent $PSScriptRoot
$UProject = Join-Path $Projekt 'Himmelsweit.uproject'

function Schritt($Text) { Write-Host "`n== $Text" -ForegroundColor Cyan }
function Gut($Text) { Write-Host "   OK  $Text" -ForegroundColor Green }
function Stopp($Text) {
    Write-Host "`nSTOPP: $Text`n" -ForegroundColor Red
    exit 1
}

function Finde-Unreal {
    if ($env:HIM_UNREAL) { return $env:HIM_UNREAL }
    $Version = (Get-Content $UProject -Raw | ConvertFrom-Json).EngineAssociation
    $Liste = Join-Path $env:ProgramData 'Epic\UnrealEngineLauncher\LauncherInstalled.dat'
    if (Test-Path $Liste) {
        $Eintrag = (Get-Content $Liste -Raw | ConvertFrom-Json).InstallationList | Where-Object { $_.AppName -eq "UE_$Version" } | Select-Object -First 1
        if ($Eintrag -and (Test-Path $Eintrag.InstallLocation)) { return $Eintrag.InstallLocation }
    }
    $Standard = "C:\Program Files\Epic Games\UE_$Version"
    if (Test-Path $Standard) { return $Standard }
    Stopp "Unreal Engine $Version wurde nicht gefunden. Installiere sie im Epic Games Launcher (Unreal Engine > Bibliothek > Plus-Zeichen > $Version)."
}

function Finde-VisualStudio {
    $VsWhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
    if (Test-Path $VsWhere) {
        $Pfad = & $VsWhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
        if ($Pfad) { return $Pfad }
    }
    Stopp 'Visual Studio mit C++ fehlt. Installiere "Visual Studio Community" und setze den Haken bei "Spieleentwicklung mit C++".'
}

function Finde-Cesium($Unreal) {
    foreach ($Ordner in @((Join-Path $Projekt 'Plugins'), (Join-Path $Unreal 'Engine\Plugins\Marketplace'), (Join-Path $Unreal 'Engine\Plugins'))) {
        if (Test-Path $Ordner) {
            $Datei = Get-ChildItem $Ordner -Filter 'CesiumForUnreal.uplugin' -Recurse -Depth 3 -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($Datei) { return $Datei.DirectoryName }
        }
    }
    Stopp 'Das Plugin "Cesium for Unreal" fehlt. Hole es kostenlos auf fab.com und installiere es im Epic Games Launcher (Bibliothek > Fab-Bibliothek > In Engine installieren).'
}

function Starte($Datei, $Argumente, $Fehlertext) {
    & $Datei @Argumente
    if ($LASTEXITCODE -ne 0) { Stopp $Fehlertext }
}
