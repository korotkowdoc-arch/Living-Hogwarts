param([Parameter(Mandatory=$true)][string]$GameRoot)
$ErrorActionPreference='Stop'
$win64=Join-Path $GameRoot 'Phoenix\Binaries\Win64'
if (!(Test-Path (Join-Path $win64 'HogwartsLegacy.exe'))) { throw 'HogwartsLegacy.exe not found. Specify the root of Hogwarts Legacy.' }
if (Get-Process HogwartsLegacy -ErrorAction SilentlyContinue) { throw 'Close Hogwarts Legacy before installing.' }
$candidates=@((Join-Path $win64 'ue4ss'),$win64) | Where-Object { (Test-Path (Join-Path $_ 'UE4SS.dll')) -and (Test-Path (Join-Path $_ 'Mods')) }
if (@($candidates).Count -ne 1) { throw 'Cannot uniquely identify existing UE4SS installation. No files changed.' }
$mods=Join-Path @($candidates)[0] 'Mods'
$target=Join-Path $mods 'LivingHogwarts'
if (Test-Path $target) { throw 'LivingHogwarts already exists; preserve your configuration before updating.' }
$src=Join-Path $PSScriptRoot 'LivingHogwarts'
Copy-Item -LiteralPath $src -Destination $target -Recurse
New-Item -ItemType File -Path (Join-Path $target 'enabled.txt') -Force | Out-Null
Write-Host "Installed $target. If your UE4SS version uses Mods/mods.txt exclusively, add LivingHogwarts : 1 without changing other entries."
