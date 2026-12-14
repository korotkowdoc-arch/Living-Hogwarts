param([switch]$Bridge)
$ErrorActionPreference='Stop'
Set-Location $PSScriptRoot
$lua=$null
foreach ($name in @('lua','lua54','lua5.4','lua53','lua5.3')) {
  $lua=Get-Command $name -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
  if ($lua) { break }
}
if (!$lua) { throw 'Lua 5.3/5.4 interpreter required on PATH' }
$paths=@(Get-ChildItem -LiteralPath 'LivingHogwarts\Scripts','tests' -Filter '*.lua' -File -Recurse | ForEach-Object { $_.FullName })
& $lua.Source 'tests/check_syntax.lua' @paths
if ($LASTEXITCODE -ne 0) { throw 'Lua syntax check failed' }
foreach ($test in @(Get-ChildItem -LiteralPath 'tests' -Filter 'test_*.lua' -File | Sort-Object Name)) {
  & $lua.Source $test.FullName
  if ($LASTEXITCODE -ne 0) { throw "Failed: $($test.Name)" }
}
& (Join-Path $PSScriptRoot 'tools/test-profile-checkpoint.ps1')
if ($Bridge) {
  $dotnet=Get-Command dotnet -CommandType Application -ErrorAction Stop | Select-Object -First 1
  & $dotnet.Source run --project 'tools/DualSenseBridge' -- --self-test
  if ($LASTEXITCODE -ne 0) { throw 'DualSense bridge build/self-test failed' }
}
Write-Host 'Local checks passed (not an in-game or hardware test).'
