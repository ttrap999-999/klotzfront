# Baut das fertige Windows-Spiel nach Paket\Windows\Himmelsweit.exe
. (Join-Path $PSScriptRoot 'Gemeinsam.ps1')
$Unreal = Finde-Unreal
Finde-Cesium $Unreal | Out-Null
if (-not (Test-Path (Join-Path $Projekt 'ThirdParty\JSBSim\lib\JSBSim.lib'))) { Stopp 'Bitte zuerst Einrichten.bat ausfuehren.' }

Schritt 'Nach versehentlich gespeicherten Schluesseln suchen'
# Cesium-Schluessel sind JSON-Web-Tokens und beginnen immer gleich
$Treffer = Get-ChildItem (Join-Path $Projekt 'Config'), (Join-Path $Projekt 'Content'), (Join-Path $Projekt 'Source') -Recurse -File |
    Where-Object { Select-String -Path $_.FullName -Pattern 'eyJhbGciOi' -SimpleMatch -Quiet }
if ($Treffer) { Stopp ("In diesen Dateien steckt ein Zugangsschluessel, bitte zuerst entfernen:`n" + (($Treffer | ForEach-Object FullName) -join "`n")) }
Gut 'keine gefunden'

Schritt 'Spiel bauen (beim ersten Mal 30 bis 90 Minuten)'
$Ziel = Join-Path $Projekt 'Paket'
Starte (Join-Path $Unreal 'Engine\Build\BatchFiles\RunUAT.bat') @('BuildCookRun', "-project=$UProject", '-noP4', '-platform=Win64', '-clientconfig=Shipping',
    '-build', '-cook', '-stage', '-pak', '-iostore', '-compressed', '-prereqs', '-archive', "-archivedirectory=$Ziel", '-utf8output') `
    'Das Spiel liess sich nicht bauen. Kopiere die Zeilen mit "Error" und schicke sie an Claude.'
$Exe = Join-Path $Ziel 'Windows\Himmelsweit.exe'
if (-not (Test-Path $Exe)) { Stopp "Es wurde keine $Exe erzeugt." }
if (-not (Test-Path (Join-Path $Ziel 'Windows\Himmelsweit\Content\Flugdaten\flughaefen.txt'))) { Stopp 'Die Flugdaten fehlen im fertigen Spiel.' }
Write-Host "`nFertig: $Exe`nZum Weitergeben den ganzen Ordner Paket\Windows als ZIP verpacken.`n" -ForegroundColor Green
