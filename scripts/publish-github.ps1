<#
.SYNOPSIS
Publishes VICE as a clean single-commit repository owned solely by you (zero upstream commit history or external contributors) and pushes to <your-user>/vice.
.EXAMPLE
.\scripts\publish-github.ps1
.\scripts\publish-github.ps1 -RepoSlug "yourname/vice" -Visibility public -WithRelease
#>
[CmdletBinding()]
param(
    [string]$RepoSlug = '',
    [ValidateSet('public', 'private')]
    [string]$Visibility = 'public',
    [switch]$WithRelease
)

$ErrorActionPreference = 'Stop'
if (Get-Variable -Name PSNativeCommandUseErrorActionPreference -ErrorAction SilentlyContinue) {
    $PSNativeCommandUseErrorActionPreference = $false
}

function Invoke-NativeQuiet {
    param([scriptblock]$Action)
    $prev = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        & $Action *>$null
        return ($LASTEXITCODE -eq 0)
    } finally {
        $ErrorActionPreference = $prev
    }
}

if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    throw 'Git is required.'
}
if (-not (Get-Command gh -ErrorAction SilentlyContinue)) {
    throw 'GitHub CLI (gh) is required. Install with: winget install --id GitHub.cli -e'
}

if (-not (Invoke-NativeQuiet { gh auth status })) {
    throw 'Authenticate first with: gh auth login'
}

if (-not $RepoSlug) {
    $login = (& gh api user --jq '.login').Trim()
    if (-not $login) { throw 'Could not detect GitHub username; pass -RepoSlug "<user>/vice".' }
    $RepoSlug = "$login/vice"
}

$prevEap = $ErrorActionPreference
$ErrorActionPreference = 'Continue'
$gitName = ((& git config user.name 2>$null) | Out-String).Trim()
$gitEmail = ((& git config user.email 2>$null) | Out-String).Trim()
$ErrorActionPreference = $prevEap

if (-not $gitName) {
    $loginName = (& gh api user --jq '.login').Trim()
    if ($loginName) { & git config user.name $loginName }
}
if (-not $gitEmail) {
    $ghId = (& gh api user --jq '.id').Trim()
    $ghLogin = (& gh api user --jq '.login').Trim()
    if ($ghId -and $ghLogin) {
        & git config user.email "${ghId}+${ghLogin}@users.noreply.github.com"
    }
}

& git checkout --orphan vice-clean
if ($LASTEXITCODE -ne 0) { throw 'git checkout --orphan failed.' }
& git add -A
& git commit -m 'Initial release of VICE (based on larp)'
if ($LASTEXITCODE -ne 0) { throw 'git commit failed.' }
& git branch -M vice-clean main
if ($LASTEXITCODE -ne 0) { throw 'git branch -M failed.' }

if (Invoke-NativeQuiet { gh repo view $RepoSlug }) {
    $remotes = @(& git remote)
    if ($remotes -contains 'origin') {
        & git remote set-url origin "https://github.com/$RepoSlug.git"
    } else {
        & git remote add origin "https://github.com/$RepoSlug.git"
    }
    & git push --force -u origin main
} else {
    $remotes = @(& git remote)
    if ($remotes -contains 'origin') {
        & git remote remove origin
    }
    & gh repo create $RepoSlug "--$Visibility" --source . --remote origin --push
}
if ($LASTEXITCODE -ne 0) { throw 'GitHub push failed' }

if ($WithRelease) {
    $assets = @('dist\vice-win64.zip', 'dist\vice-amd-win64.zip', 'dist\SHA256SUMS.txt', 'dist\SHA256SUMS-AMD.txt') |
        Where-Object { Test-Path -LiteralPath $_ }
    if ($assets.Count -gt 0) {
        & gh release create 'v1.0.0' @assets --repo $RepoSlug --title 'VICE — 30 FPS RTX 5050 + AMD Edition' --notes-file 'UPGRADES.md'
    }
}

Write-Host "Published clean VICE repository to https://github.com/$RepoSlug (single commit authored by you)."
