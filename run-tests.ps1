$ErrorActionPreference='Stop'
Set-Location $PSScriptRoot
$lua=Get-Command lua -ErrorAction SilentlyContinue
if (!$lua) { $lua=Get-Command lua54 -ErrorAction SilentlyContinue }
if (!$lua) { throw 'Lua 5.3/5.4 interpreter required on PATH' }
foreach ($test in @('test_core','test_adapter','test_runtime','test_activities','test_life','test_companion','test_school_beasts','test_meals_shared','test_flight','test_field','test_guide','test_economy_contracts','test_telemetry')) {
  & $lua.Source "tests/$test.lua"
  if ($LASTEXITCODE -ne 0) { throw "Failed: $test" }
}
