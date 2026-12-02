$ErrorActionPreference='Stop'
$root=Join-Path ([IO.Path]::GetTempPath()) ('lh-checkpoint-test-'+[Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $root | Out-Null
try {
    $save=Join-Path $root 'HL-00-00.sav'
    $profile=Join-Path $root 'student.lh3'
    $archive=Join-Path $root 'archive'
    $dest=Join-Path $root 'restored.lh3'
    [IO.File]::WriteAllBytes($save,[byte[]](1,2,3,4))
    [IO.File]::WriteAllText($profile,("LH3`travenclaw`t53747564656e74`n"),[Text.UTF8Encoding]::new($false))
    $script=Join-Path $PSScriptRoot 'profile-checkpoint.ps1'
    & $script -Action Capture -Archive $archive -SaveFile $save -Profile $profile
    & $script -Action Restore -Archive $archive -SaveFile $save -Destination $dest
    if ((Get-FileHash $profile).Hash -ne (Get-FileHash $dest).Hash) { throw 'Restored bytes differ.' }
    $refused=$false
    try { & $script -Action Restore -Archive $archive -SaveFile $save -Destination $dest } catch { $refused=$true }
    if (!$refused) { throw 'Existing destination was not refused.' }
    [IO.File]::WriteAllBytes($save,[byte[]](1,2,3,5))
    $refused=$false
    try { & $script -Action Restore -Archive $archive -SaveFile $save -Destination (Join-Path $root 'other.lh3') } catch { $refused=$true }
    if (!$refused) { throw 'Modified save was not refused.' }
    Write-Host 'PASS: exact-byte checkpoint, no overwrite, modified save refusal.'
} finally { Remove-Item -LiteralPath $root -Recurse -Force }
