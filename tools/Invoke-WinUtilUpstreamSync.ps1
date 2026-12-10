<#
.SYNOPSIS
    Brings new upstream ChrisTitusTech/winutil changes into this fork and keeps the Zu Techy branding.

.DESCRIPTION
    Applies the upstream diff between the last synced commit (stored in .github/upstream-commit) and
    the given upstream ref as a three-way patch, so local branding survives unless upstream rewrites
    the same lines. Known upstream endpoints are then rewritten to the fork's, and the run fails if
    any upstream branding is left in the compiled sources. Run it from the repository root, with the
    upstream repository fetched. It stages its changes but does not commit them.

.PARAMETER UpstreamRef
    The upstream commit or ref to sync to.

.OUTPUTS
    Writes changed, code_changed and upstream_commit to $env:GITHUB_OUTPUT when it is set.
#>
[CmdletBinding()]
param(
    [string]$UpstreamRef = 'upstream/main'
)

$ErrorActionPreference = 'Stop'

$markerPath = '.github/upstream-commit'
$forkScriptUrl = 'https://raw.githubusercontent.com/ZuanCrisp/Windows-Utility/master/winutil.ps1'

# Only what Compile.ps1 and the tests consume comes from upstream: its docs (Astro), workflows and
# triage tooling are its own, and this fork keeps a Hugo docs site.
$syncPaths = @(
    'functions', 'config', 'scripts', 'xaml', 'pester', 'lint',
    'tools/autounattend.xml', 'tools/New-WinUtilIcon.ps1', 'Compile.ps1',
    ':(exclude)pester/devdocs-generator.Tests.ps1',
    ':(exclude)pester/triage-tools.Tests.ps1'
)
$brandedPaths = @('functions', 'scripts', 'xaml', 'pester', 'lint', 'Compile.ps1')

$replacements = [ordered]@{
    'https://github.com/ChrisTitusTech/winutil/releases/latest/download/winutil.ps1' = $forkScriptUrl
    'https://christitus.com/win'                                                     = $forkScriptUrl
    'https://github.com/ChrisTitusTech/powershell-profile/'                          = 'https://github.com/ZuanCrisp/powershell-profile/'
    'https://winutil.christitus.com/'                                                = 'https://github.com/ZuanCrisp/Windows-Utility'
}

function Invoke-Git {
    $output = & git @args 2>&1
    if ($LASTEXITCODE -ne 0) {
        throw "git $($args -join ' ') failed: $($output -join "`n")"
    }
    $output
}

function Set-SyncOutput {
    param([string]$Name, [string]$Value)
    Write-Host "$Name=$Value"
    if ($env:GITHUB_OUTPUT) {
        Add-Content -LiteralPath $env:GITHUB_OUTPUT -Value "$Name=$Value"
    }
}

$lastCommit = (Get-Content -LiteralPath $markerPath -Raw).Trim()
$newCommit = (Invoke-Git rev-parse "$UpstreamRef^{commit}").Trim()
Set-SyncOutput -Name 'upstream_commit' -Value $newCommit

if ($lastCommit -eq $newCommit) {
    Write-Host "Already synced to upstream $newCommit."
    Set-SyncOutput -Name 'changed' -Value 'false'
    Set-SyncOutput -Name 'code_changed' -Value 'false'
    return
}

Invoke-Git merge-base --is-ancestor $lastCommit $newCommit | Out-Null

$patchPath = Join-Path ([System.IO.Path]::GetTempPath()) "winutil-upstream-$($newCommit.Substring(0, 12)).patch"
# --output keeps the patch byte for byte; piping it through PowerShell would drop CR line endings
Invoke-Git diff --binary "--output=$patchPath" $lastCommit $newCommit -- @syncPaths | Out-Null

$codeChanged = (Get-Item -LiteralPath $patchPath).Length -gt 0
if ($codeChanged) {
    $applyOutput = & git apply -3 --index --whitespace=nowarn $patchPath 2>&1
    $applyExit = $LASTEXITCODE
    $applyOutput | ForEach-Object { Write-Host $_ }
    if ($applyExit -ne 0) {
        $conflicts = @(& git diff --name-only --diff-filter=U)
        throw "Upstream changes did not apply cleanly. Conflicted files: $($conflicts -join ', ')"
    }
}
Remove-Item -LiteralPath $patchPath -Force

$brandedFiles = @(Invoke-Git ls-files -- @brandedPaths)
foreach ($file in $brandedFiles) {
    $bytes = [System.IO.File]::ReadAllBytes($file)
    $hasBom = $bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF
    $text = [System.Text.Encoding]::UTF8.GetString($bytes, ($hasBom ? 3 : 0), $bytes.Length - ($hasBom ? 3 : 0))
    $updated = $text
    foreach ($entry in $replacements.GetEnumerator()) {
        $updated = $updated.Replace($entry.Key, $entry.Value)
    }
    if ($updated -cne $text) {
        [System.IO.File]::WriteAllText((Resolve-Path -LiteralPath $file), $updated, [System.Text.UTF8Encoding]::new($hasBom))
        Invoke-Git add -- $file | Out-Null
        Write-Host "Rebranded $file"
    }
}

# Anything left is upstream branding the replacements do not know, such as a new link or the
# sponsor list, and needs a person to choose the fork's version.
$leftovers = @(& git grep -n -I -i -E 'christitus|chris titus' -- @brandedPaths)
if ($leftovers.Count -gt 0) {
    $leftovers | ForEach-Object { Write-Host $_ }
    throw "Upstream branding remains in $($leftovers.Count) line(s); rebrand them by hand."
}

Set-Content -LiteralPath $markerPath -Value $newCommit -Encoding ascii
Invoke-Git add -- $markerPath | Out-Null

Set-SyncOutput -Name 'changed' -Value 'true'
Set-SyncOutput -Name 'code_changed' -Value ($codeChanged ? 'true' : 'false')
