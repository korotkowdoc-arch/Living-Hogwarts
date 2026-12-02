param([Parameter(Mandatory=$true)][string]$GameRoot,[switch]$Update)
$ErrorActionPreference='Stop'
$win64=Join-Path $GameRoot 'Phoenix\Binaries\Win64'
if (!(Test-Path (Join-Path $win64 'HogwartsLegacy.exe') -PathType Leaf)) { throw 'HogwartsLegacy.exe not found. Specify the root of Hogwarts Legacy.' }
if (Get-Process HogwartsLegacy -ErrorAction SilentlyContinue) { throw 'Close Hogwarts Legacy before installing.' }
$candidates=@((Join-Path $win64 'ue4ss'),$win64) | Where-Object { (Test-Path (Join-Path $_ 'UE4SS.dll')) -and (Test-Path (Join-Path $_ 'Mods')) }
if (@($candidates).Count -ne 1) { throw 'Cannot uniquely identify existing UE4SS installation. No files changed.' }
$ue4ss=@($candidates)[0]
$mods=Join-Path $ue4ss 'Mods'
$target=Join-Path $mods 'LivingHogwarts'
$src=Join-Path $PSScriptRoot 'LivingHogwarts'
if (!(Test-Path (Join-Path $src 'Scripts\main.lua') -PathType Leaf)) { throw 'Source package is incomplete.' }
$exists=Test-Path -LiteralPath $target
if ($exists -and !$Update) { throw 'LivingHogwarts exists. Use -Update to stage a new version and retain a backup.' }
foreach ($dir in @($mods,$target,(Join-Path $target 'Scripts'))) {
  if ((Test-Path -LiteralPath $dir) -and ((Get-Item -LiteralPath $dir -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
    throw "Refusing reparse point: $dir"
  }
}
$token=[Guid]::NewGuid().ToString('N')
$stage=Join-Path $ue4ss "LivingHogwarts-stage-$token"
$backup=$null
try {
  Copy-Item -LiteralPath $src -Destination $stage -Recurse
  $stagedScripts=Join-Path $stage 'Scripts'
  if (!(Test-Path (Join-Path $stagedScripts 'main.lua') -PathType Leaf)) { throw 'Staging failed.' }
  if ($exists) {
    $oldScripts=Join-Path $target 'Scripts'
    foreach ($name in @('lh_user_config.lua','lh_legacy_config.lua')) {
      $old=Join-Path $oldScripts $name
      if (Test-Path -LiteralPath $old -PathType Leaf) { Copy-Item -LiteralPath $old -Destination (Join-Path $stagedScripts $name) -Force }
    }
    # Preserve pre-0.3 edited configuration once, while letting new defaults add keys.
    $legacy=Join-Path $stagedScripts 'lh_legacy_config.lua'
    if (!(Test-Path (Join-Path $oldScripts 'lh_settings.lua')) -and !(Test-Path $legacy)) {
      $old=Join-Path $oldScripts 'lh_config.lua'
      if (Test-Path -LiteralPath $old -PathType Leaf) { Copy-Item -LiteralPath $old -Destination $legacy }
    }
    # Keep user data in the mod directory, but never mix previous script implementations.
    foreach ($entry in @(Get-ChildItem -LiteralPath $target -Force)) {
      if ($entry.Name -in @('Scripts','enabled.txt')) { continue }
      if ($entry.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Refusing linked user data: $($entry.FullName)" }
      $dest=Join-Path $stage $entry.Name
      if (!(Test-Path -LiteralPath $dest)) { Copy-Item -LiteralPath $entry.FullName -Destination $dest -Recurse }
    }
    foreach ($entry in @(Get-ChildItem -LiteralPath $oldScripts -Force -ErrorAction SilentlyContinue)) {
      if ($entry.Extension -eq '.lua') { continue }
      if ($entry.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Refusing linked user data: $($entry.FullName)" }
      $dest=Join-Path $stagedScripts $entry.Name
      if (!(Test-Path -LiteralPath $dest)) { Copy-Item -LiteralPath $entry.FullName -Destination $dest -Recurse }
    }
  }
  if (!$exists -or (Test-Path (Join-Path $target 'enabled.txt'))) {
    New-Item -ItemType File -Path (Join-Path $stage 'enabled.txt') -Force | Out-Null
  }
  if (Get-Process HogwartsLegacy -ErrorAction SilentlyContinue) { throw 'Game started during staging; update aborted.' }
  if ($exists) {
    $backups=Join-Path $ue4ss 'LivingHogwarts-backups'
    New-Item -ItemType Directory -Path $backups -Force | Out-Null
    $backup=Join-Path $backups ("$(Get-Date -Format yyyyMMdd-HHmmss)-$token")
    Move-Item -LiteralPath $target -Destination $backup
  }
  Move-Item -LiteralPath $stage -Destination $target
} catch {
  if ($backup -and (Test-Path -LiteralPath $backup) -and !(Test-Path -LiteralPath $target)) {
    Move-Item -LiteralPath $backup -Destination $target
  }
  throw
} finally {
  if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Recurse -Force }
}
Write-Host "Installed $target"
if ($backup) { Write-Host "Previous version backed up outside Mods: $backup" }
Write-Host 'Mods/mods.txt and other mods were not changed. Edit Scripts/lh_user_config.lua for overrides.'
