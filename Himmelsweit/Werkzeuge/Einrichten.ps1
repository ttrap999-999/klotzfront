# Richtet Himmelsweit auf diesem Windows-PC ein. Aufruf: Rechtsklick > "Mit PowerShell ausfuehren"
# oder Doppelklick auf Einrichten.bat im Projektordner. Kann beliebig oft laufen.
. (Join-Path $PSScriptRoot 'Gemeinsam.ps1')

Schritt 'Programme suchen'
$Unreal = Finde-Unreal;            Gut "Unreal Engine: $Unreal"
$Vs = Finde-VisualStudio;          Gut "Visual Studio: $Vs"
$Cesium = Finde-Cesium $Unreal;    Gut "Cesium: $Cesium"
$CMake = Join-Path $Vs 'Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe'
if (-not (Test-Path $CMake)) {
    $Gefunden = Get-Command cmake.exe -ErrorAction SilentlyContinue
    if (-not $Gefunden) { Stopp 'CMake fehlt. Oeffne den Visual Studio Installer > Aendern > Einzelne Komponenten > "C++-CMake-Tools fuer Windows".' }
    $CMake = $Gefunden.Source
}
Gut "CMake: $CMake"

Schritt 'Flugphysik JSBSim 1.3.3 (Open Source, LGPL) holen und bauen'
$Ziel = Join-Path $Projekt 'ThirdParty\JSBSim'
$Lib = Join-Path $Ziel 'lib\JSBSim.lib'
if (Test-Path $Lib) { Gut 'ist schon da' }
else {
    # Kurzer Pfad ohne Sonderzeichen: der Compiler vertraegt keine sehr langen Pfade
    $Bau = Join-Path $env:TEMP 'him_jsbsim'
    New-Item -ItemType Directory -Force $Bau, (Join-Path $Ziel 'lib'), (Join-Path $Ziel 'include') | Out-Null
    $Zip = Join-Path $Bau 'jsbsim.zip'
    $Quelle = Join-Path $Bau 'jsbsim-1.3.3'
    if (-not (Test-Path (Join-Path $Quelle 'CMakeLists.txt'))) {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $ProgressPreference = 'SilentlyContinue'
        try { Invoke-WebRequest 'https://github.com/JSBSim-Team/jsbsim/archive/refs/tags/v1.3.3.zip' -OutFile $Zip -UseBasicParsing }
        catch { Stopp "JSBSim konnte nicht geladen werden. Ist das Internet erreichbar? ($($_.Exception.Message))" }
        Expand-Archive $Zip $Bau -Force
    }
    $Out = Join-Path $Bau 'bau'
    Starte $CMake @('-S', $Quelle, '-B', $Out, '-A', 'x64', '-DBUILD_SHARED_LIBS=OFF', '-DBUILD_PYTHON_MODULE=OFF', '-DBUILD_DOCS=OFF',
        '-DCMAKE_POLICY_DEFAULT_CMP0091=NEW', '-DCMAKE_MSVC_RUNTIME_LIBRARY=MultiThreadedDLL') 'JSBSim konnte nicht vorbereitet werden (CMake-Fehler steht oben).'
    Starte $CMake @('--build', $Out, '--config', 'Release', '--target', 'libJSBSim', '--parallel') 'JSBSim konnte nicht gebaut werden (Fehler steht oben).'
    $Gebaut = Get-ChildItem $Out -Filter 'JSBSim.lib' -Recurse | Sort-Object LastWriteTime | Select-Object -Last 1
    if (-not $Gebaut) { Stopp 'JSBSim.lib wurde nicht gefunden.' }
    $Src = Join-Path $Quelle 'src'
    Get-ChildItem $Src -Include '*.h', '*.hxx', '*.hpp' -Recurse | ForEach-Object {
        $Nach = Join-Path (Join-Path $Ziel 'include') $_.FullName.Substring($Src.Length + 1)
        New-Item -ItemType Directory -Force (Split-Path $Nach) | Out-Null
        Copy-Item $_.FullName $Nach -Force
    }
    Copy-Item (Join-Path $Quelle 'COPYING') (Join-Path $Ziel 'LIZENZ-LGPL.txt') -Force
    Copy-Item $Gebaut.FullName $Lib -Force # zuletzt: nur ein vollstaendiger Stand gilt als fertig
    Gut 'gebaut'
}

Schritt 'Spielcode uebersetzen (beim ersten Mal 5 bis 20 Minuten)'
Starte (Join-Path $Unreal 'Engine\Build\BatchFiles\Build.bat') @('HimmelsweitEditor', 'Win64', 'Development', "-Project=$UProject", '-WaitMutex') `
    'Der Code liess sich nicht uebersetzen. Kopiere die roten Zeilen mit "error" und schicke sie an Claude.'
Gut 'uebersetzt'

Schritt 'Materialien und Blueprints anlegen'
$Skript = Join-Path $Projekt 'Content\Python\himmelsweit_einrichten.py'
& (Join-Path $Unreal 'Engine\Binaries\Win64\UnrealEditor-Cmd.exe') $UProject '-run=pythonscript' "-script=$Skript" '-unattended' '-nosplash' '-stdout'
if (Test-Path (Join-Path $Projekt 'Content\Himmelsweit\Materialien\M_HimWolken.uasset')) { Gut 'angelegt' }
else { Write-Host '   Hinweis: nicht alles wurde angelegt. Der Editor versucht es beim Oeffnen noch einmal; das Spiel laeuft auch ohne.' -ForegroundColor Yellow }

Write-Host "`nFertig. Doppelklicke jetzt Himmelsweit.uproject und druecke im Editor auf den gruenen Play-Pfeil.`n" -ForegroundColor Green
