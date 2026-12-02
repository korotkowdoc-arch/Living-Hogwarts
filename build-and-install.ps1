param([Parameter(Mandatory=$true)][string]$GameRoot,[switch]$Update,[switch]$Bridge)
$ErrorActionPreference='Stop'
& (Join-Path $PSScriptRoot 'run-tests.ps1') -Bridge:$Bridge
& (Join-Path $PSScriptRoot 'install.ps1') -GameRoot $GameRoot -Update:$Update
