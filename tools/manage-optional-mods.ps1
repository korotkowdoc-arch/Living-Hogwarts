# List UE4SS mod folders or move explicitly selected ones outside Mods. No deletion.
[CmdletBinding(SupportsShouldProcess=$true)]
param([Parameter(Mandatory=$true)][string]$GameRoot,
      [ValidateSet('List','Quarantine','Restore')][string]$Action='List',
      [string[]]$Names=@(),[string]$Batch)
$ErrorActionPreference='Stop'
$win=Join-Path $GameRoot 'Phoenix\Binaries\Win64'
if (!(Test-Path -LiteralPath (Join-Path $win 'HogwartsLegacy.exe') -PathType Leaf)) { throw 'Invalid game root.' }
$candidates=@((Join-Path $win 'ue4ss'),$win) | Where-Object { (Test-Path -LiteralPath (Join-Path $_ 'UE4SS.dll')) -and (Test-Path -LiteralPath (Join-Path $_ 'Mods') -PathType Container) }
if (@($candidates).Count -ne 1) { throw 'Cannot identify UE4SS uniquely.' }
$ue=@($candidates)[0]; $mods=Join-Path $ue 'Mods'; $vault=Join-Path $ue 'LivingHogwarts-optional-mods'
function Assert-PlainDirectory([string]$Path) {
  $i=Get-Item -LiteralPath $Path -Force
  if (!$i.PSIsContainer -or ($i.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw "Not a plain directory: $Path" }
}
Assert-PlainDirectory $ue; Assert-PlainDirectory $mods
if ($Action -eq 'List') {
  Get-ChildItem -LiteralPath $mods -Directory -Force | Select-Object Name,@{Name='EnabledMarker';Expression={Test-Path -LiteralPath (Join-Path $_.FullName 'enabled.txt')}}
  if (Test-Path -LiteralPath $vault) { Assert-PlainDirectory $vault; Get-ChildItem -LiteralPath $vault -Directory | Select-Object Name }
  return
}
if (Get-Process HogwartsLegacy -ErrorAction SilentlyContinue) { throw 'Close the game first.' }
if (!$Names -or @($Names).Count -eq 0) { throw 'Specify exact mod folder names. Wildcards are not supported.' }
$protected=@('LivingHogwarts','UE4SS','BPModLoaderMod','LuaConsoleMod','ConsoleCommandsMod','ConsoleEnablerMod','Keybinds','CheatManagerEnablerMod','jsbLuaProfilerMod','shared','__shared')
if (@($Names | Sort-Object -Unique).Count -ne @($Names).Count) { throw 'Duplicate names.' }
foreach ($name in $Names) {
  if ($name -notmatch '^[A-Za-z0-9_][A-Za-z0-9_. -]{0,100}$' -or $name.EndsWith('.') -or $name.EndsWith(' ') -or $name -in $protected) { throw "Protected or invalid name: $name" }
}
if ($Action -eq 'Quarantine') {
  if ($Batch) { throw 'A quarantine batch is created automatically.' }
  $Batch=(Get-Date -Format yyyyMMdd-HHmmss)+'-'+[Guid]::NewGuid().ToString('N')
}
if ($Batch -notmatch '^[0-9]{8}-[0-9]{6}-[a-f0-9]{32}$') { throw 'Invalid batch name.' }
$folder=Join-Path $vault $Batch
if (Test-Path -LiteralPath $vault) { Assert-PlainDirectory $vault }
if ($Action -eq 'Restore') { Assert-PlainDirectory $folder }
elseif (Test-Path -LiteralPath $folder) { throw 'Batch already exists.' }
$from=if ($Action -eq 'Quarantine') { $mods } else { $folder }
$to=if ($Action -eq 'Quarantine') { $folder } else { $mods }
# Preflight the entire requested set before changing anything.
foreach ($name in $Names) {
  Assert-PlainDirectory (Join-Path $from $name)
  if (Test-Path -LiteralPath (Join-Path $to $name)) { throw "Destination already exists: $name" }
}
if (!$PSCmdlet.ShouldProcess(($Names -join ', '),$Action+' to '+$to)) { return }
if ($Action -eq 'Quarantine') {
  New-Item -ItemType Directory -Path $folder -Force | Out-Null
  Assert-PlainDirectory $vault; Assert-PlainDirectory $folder
}
$moved=@()
try {
  foreach ($name in $Names) {
    if (Get-Process HogwartsLegacy -ErrorAction SilentlyContinue) { throw 'Game started.' }
    Move-Item -LiteralPath (Join-Path $from $name) -Destination (Join-Path $to $name) -ErrorAction Stop
    $moved+= $name
  }
} catch {
  foreach ($name in $moved) {
    if (!(Test-Path -LiteralPath (Join-Path $from $name))) {
      Move-Item -LiteralPath (Join-Path $to $name) -Destination (Join-Path $from $name) -ErrorAction Continue
    }
  }
  throw
}
Write-Host "Batch: $Batch"
Write-Host 'Folders moved, not deleted. mods.txt, Paks, saves and other files were not edited.'
