# Offline, exact-byte checkpoints. Never modifies the vanilla save or overwrites a profile.
[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][ValidateSet('Capture','Restore','List')][string]$Action,
    [Parameter(Mandatory=$true)][string]$Archive,
    [string]$SaveFile,
    [string]$Profile,
    [string]$Destination
)
$ErrorActionPreference='Stop'
if (Get-Process HogwartsLegacy -ErrorAction SilentlyContinue) { throw 'Close Hogwarts Legacy before checkpoint operations.' }
function Full([string]$Path) {
    if ([string]::IsNullOrWhiteSpace($Path)) { throw 'A required path is missing.' }
    return [IO.Path]::GetFullPath($Path)
}
function Read-LhHeader([string]$Path) {
    $stream=[IO.File]::Open($Path,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::Read)
    try {
        $reader=[IO.StreamReader]::new($stream,[Text.Encoding]::UTF8,$true,1024,$true)
        try { $header=$reader.ReadLine() } finally { $reader.Dispose() }
    } finally { $stream.Dispose() }
    if ($header -notmatch '^LH3\t(gryffindor|slytherin|ravenclaw|hufflepuff)\t[0-9a-f]*$') { throw 'Not a valid LH3 profile header.' }
    return $header
}
function Require-File([string]$Path,[string]$Extension) {
    $p=Full $Path
    if (![IO.File]::Exists($p)) { throw "File not found: $p" }
    if ($Extension -and [IO.Path]::GetExtension($p) -ine $Extension) { throw "Expected $Extension file: $p" }
    if ((Get-Item -LiteralPath $p -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Refusing linked file: $p" }
    return $p
}
function Hash([string]$Path) { return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant() }
function Same([string]$A,[string]$B) { return [string]::Equals($A,$B,[StringComparison]::OrdinalIgnoreCase) }
$archivePath=Full $Archive
if ($Action -eq 'List') {
    if (!(Test-Path -LiteralPath $archivePath -PathType Container)) { return }
    Get-ChildItem -LiteralPath $archivePath -Directory | Where-Object { $_.Name -match '^[a-f0-9]{64}$' } | ForEach-Object {
        $meta=Join-Path $_.FullName 'checkpoint.json'
        if (Test-Path -LiteralPath $meta -PathType Leaf) {
            $m=Get-Content -LiteralPath $meta -Raw | ConvertFrom-Json
            [pscustomobject]@{Save=$m.SaveName;Captured=$m.CapturedUtc;SaveSHA256=$m.SaveSHA256;ProfileSHA256=$m.ProfileSHA256}
        }
    }
    return
}
$save=Require-File $SaveFile '.sav'
$saveHash=Hash $save
$dir=Join-Path $archivePath $saveHash
if ($Action -eq 'Capture') {
    $source=Require-File $Profile ''
    if ((Same $source $save) -or [IO.Path]::GetExtension($source) -ieq '.sav') { throw 'Profile must not be a vanilla save.' }
    $header=Read-LhHeader $source
    $profileHash=Hash $source
    New-Item -ItemType Directory -Path $archivePath -Force | Out-Null
    if (Test-Path -LiteralPath $dir) {
        $existing=Join-Path $dir 'profile.lh3'
        $metadata=Join-Path $dir 'checkpoint.json'
        if ((Test-Path -LiteralPath $existing -PathType Leaf) -and (Test-Path -LiteralPath $metadata -PathType Leaf) -and (Hash $existing) -eq $profileHash) {
            Write-Host "Identical checkpoint already exists: $dir"
            return
        }
        throw 'A different profile is already archived for these exact save bytes. Refusing to replace it.'
    }
    $stage=Join-Path $archivePath ('.stage-'+[Guid]::NewGuid().ToString('N'))
    try {
        New-Item -ItemType Directory -Path $stage | Out-Null
        $copy=Join-Path $stage 'profile.lh3'
        Copy-Item -LiteralPath $source -Destination $copy
        if ((Hash $copy) -ne $profileHash -or (Hash $source) -ne $profileHash -or (Hash $save) -ne $saveHash) { throw 'Source changed during capture.' }
        $m=[ordered]@{Version=1;SaveName=[IO.Path]::GetFileName($save);SaveSHA256=$saveHash;ProfileSHA256=$profileHash;ProfileHeader=$header;CapturedUtc=[DateTime]::UtcNow.ToString('o')}
        $m | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $stage 'checkpoint.json') -Encoding UTF8
        if (Get-Process HogwartsLegacy -ErrorAction SilentlyContinue) { throw 'Game started during capture; aborted.' }
        [IO.Directory]::Move($stage,$dir)
    } finally {
        if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Recurse -Force }
    }
    Write-Host "Checkpoint captured: $dir"
    return
}
$metaPath=Join-Path $dir 'checkpoint.json'
$source=Join-Path $dir 'profile.lh3'
if (!(Test-Path -LiteralPath $metaPath -PathType Leaf) -or !(Test-Path -LiteralPath $source -PathType Leaf)) { throw 'No checkpoint matches the exact SHA-256 of this save.' }
$m=Get-Content -LiteralPath $metaPath -Raw | ConvertFrom-Json
if ($m.Version -ne 1 -or $m.SaveSHA256 -ne $saveHash -or $m.ProfileSHA256 -ne (Hash $source) -or $m.ProfileHeader -ne (Read-LhHeader $source)) { throw 'Checkpoint metadata or profile is corrupt.' }
$dest=Full $Destination
if ((Same $dest $save) -or [IO.Path]::GetExtension($dest) -ieq '.sav' -or (Test-Path -LiteralPath $dest)) { throw 'Destination must be a NEW profile file (not a vanilla save).' }
if (!(Test-Path -LiteralPath ([IO.Path]::GetDirectoryName($dest)) -PathType Container)) { throw 'Destination directory must already exist.' }
$temp=$dest+'.stage-'+[Guid]::NewGuid().ToString('N')
try {
    Copy-Item -LiteralPath $source -Destination $temp
    if ((Hash $temp) -ne $m.ProfileSHA256 -or (Hash $save) -ne $saveHash) { throw 'Checkpoint or save changed during restore.' }
    if (Get-Process HogwartsLegacy -ErrorAction SilentlyContinue) { throw 'Game started during restore; aborted.' }
    [IO.File]::Move($temp,$dest)
} finally {
    if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp -Force }
}
Write-Host "Restored NEW profile: $dest"
Write-Host 'Set profile_path to this file and explicitly bind it in the matching loaded game.'
