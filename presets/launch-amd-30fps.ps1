<#
.SYNOPSIS
Launches VICE in AMD Radeon RDNA compatibility mode (bounded amdxc64 workers,
FSR upscaling priority, continuous AMD shader-cache working-set trim).
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$GameExe,
    [string]$ViceExe = '.\vice.exe',
    [string]$CardBudgetMb = ''
)

$ErrorActionPreference = 'Stop'

$env:LARP_AMD_COMPAT = '1'
$env:LARP_HOST_AMD = '1'
$env:LARP_PSO_WORKERS = '4'
$env:LARP_TIGHT_RAM = '1'
$env:LARP_VRAM_MARGIN_MB = '640'
$env:LARP_PLACE_MOVE_MB = '16'
$env:LARP_TEX_BLOCK_MB = '32'
$env:LARP_KEPT_MIPS_MB = '192'
$env:LARP_STAGING_IDLE_ARENAS = '1'
$env:LARP_DRIVER_CACHE_TRIM = '1'
$env:LARP_FILLED_LEVELS = '1'
$env:LARP_FRAME_SPIN_US = '500'
$env:LARP_DSTORAGE_CACHE_GB = '1'
$env:LARP_SUBRENDER_WORKERS = '4'

$argsList = @('run', $GameExe, '--execute', '--console', 'series-s')
if ($CardBudgetMb) {
    $argsList += @('--card-budget', $CardBudgetMb)
}

& $ViceExe @argsList
