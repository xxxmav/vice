<#
.SYNOPSIS
Builds and packages the portable AMD Radeon Edition Windows x64 release (vice-amd-win64.zip).
.DESCRIPTION
Compiles vice.exe with default host settings optimized for AMD RDNA 2/3/4 GPUs
(bounded amdxc64 compile concurrency, FSR 3.1/4 upscaler priority, continuous AMD
DXCache working-set trim, and tight-RAM texture detiling) and bundles the AMD
30 FPS preset + PowerShell launcher wrapper.
#>
[CmdletBinding()]
param(
    [string]$TargetDir = $env:CARGO_TARGET_DIR,
    [string]$LauncherExe = '',
    [switch]$SkipBuild,
    [switch]$Help
)

$ErrorActionPreference = 'Stop'
if ($Help) {
    Get-Help $PSCommandPath -Detailed
    return
}

$repo = (Get-Item -LiteralPath (Join-Path $PSScriptRoot '..')).FullName
$standardScript = Join-Path $PSScriptRoot 'build-release.ps1'

if (-not $SkipBuild) {
    & $standardScript -TargetDir $TargetDir -LauncherExe $LauncherExe
} else {
    & $standardScript -TargetDir $TargetDir -LauncherExe $LauncherExe -SkipBuild
}

$dist = Join-Path $repo 'dist'
$baseRelease = Join-Path $dist 'vice-win64'
$amdPackage = 'vice-amd-win64'
$amdRelease = Join-Path $dist $amdPackage
$amdZip = Join-Path $dist "$amdPackage.zip"

if (Test-Path -LiteralPath $amdRelease) {
    Remove-Item -LiteralPath $amdRelease -Recurse -Force
}
Copy-Item -LiteralPath $baseRelease -Destination $amdRelease -Recurse -Force

$amdNotes = @"
# VICE — AMD Radeon Edition (RDNA 2 / 3 / 4)

Built for RX 6000 / 7000 / 9000 series GPUs on Windows x64:

1. Automatic GPU vendor detection (`0x1002`) enables `LARP_AMD_COMPAT=1`, caps PSO workers (`<= 4`) to prevent `amdxc64.dll` heap crashes, and bypasses NVAPI Reflex probes.
2. Continuous driver shader-cache working-set trimming scans `\AMD\DxCache\`, `\AMD\D3DSCache\`, and `\D3DSCache\` mappings to keep 16 GB system RAM responsive.
3. Frame Generation & Upscaling automatically select FidelityFX FSR 3.1 / FSR 4 (`amd_fidelityfx_loader_dx12.dll`).
4. Launch using `presets\launch-amd-30fps.ps1 -GameExe "<path>\game_scarlett_master.exe"` or apply `presets\amd-rdna-30fps.ini`.
"@

Set-Content -LiteralPath (Join-Path $amdRelease 'AMD-README.md') -Value $amdNotes -Encoding utf8
Copy-Item -LiteralPath (Join-Path $amdRelease 'presets\launch-amd-30fps.ps1') -Destination (Join-Path $amdRelease 'Launch-VICE-AMD.ps1') -Force

Add-Type -AssemblyName System.IO.Compression.FileSystem
if (Test-Path -LiteralPath $amdZip) { Remove-Item -LiteralPath $amdZip -Force }
[IO.Compression.ZipFile]::CreateFromDirectory($amdRelease, $amdZip, [IO.Compression.CompressionLevel]::Optimal, $false)
$amdHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $amdZip).Hash.ToLowerInvariant()
Set-Content -LiteralPath (Join-Path $dist 'SHA256SUMS-AMD.txt') -Value "$amdHash  $amdPackage.zip" -Encoding ascii

Write-Host "Wrote $amdZip and SHA256SUMS-AMD.txt."
