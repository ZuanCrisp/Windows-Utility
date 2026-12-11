<#
.SYNOPSIS
    Brings new upstream ChrisTitusTech/winutil changes into this fork and keeps the Zu Techy branding.

.DESCRIPTION
    Applies the upstream diff between the last synced commit (stored in .github/upstream-commit) and
    the given upstream ref as a three-way patch, so the fork's changes survive. Where upstream and
    the fork changed the same lines, upstream's side wins for those lines only, and the fork's
    branding blocks (banner, About, sponsors) and endpoints are then put back. Any upstream branding
    still left in the compiled sources is listed in the leftovers output. Run it from the repository root, with
    the upstream repository fetched. It stages its changes but does not commit them.

.PARAMETER UpstreamRef
    The upstream commit or ref to sync to.

.OUTPUTS
    Writes changed, code_changed, upstream_commit, resolved (files whose conflicts took upstream's
    side) and leftovers (lines with upstream branding) to $env:GITHUB_OUTPUT when it is set.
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
    'https://github.com/ChrisTitusTech/winutil/releases/tag/'                        = 'https://github.com/ZuanCrisp/Windows-Utility/releases/tag/'
    'https://github.com/ChrisTitusTech/winutil'                                      = 'https://github.com/ZuanCrisp/Windows-Utility'
}

# Fork blocks restored whole when upstream's version of them comes back, matched by these patterns.
$forkBlocks = @(
    @{ Path = 'scripts/start.ps1'; Pattern = '(?s)\A<#\r?\n\.NOTES\r?\n.*?\r?\n#>' }
    @{ Path = 'scripts/main.ps1'; Pattern = '(?s)Write-Host @"\r?\n.*?\r?\n"@' }
    @{ Path = 'functions/private/Start-WinUtilUserInterface.ps1'; Pattern = '(?s)\$authorInfo = @"\r?\nAuthor\s*:.*?\r?\n"@' }
    @{ Path = 'functions/private/Start-WinUtilUserInterface.ps1'; Pattern = '(?s)\$sync\["SponsorMenuItem"\]\.Add_Click\(\{.*?\r?\n    \}\)' }
    @{ Path = 'functions/private/Invoke-WinUtilSponsors.ps1'; Pattern = '(?s)\AFunction Invoke-WinUtilSponsors \{.*?\r?\n\}' }
)
$upstreamBrandingPattern = 'christitus|chris titus'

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

function Read-TextFile {
    param([string]$Path)
    $bytes = [System.IO.File]::ReadAllBytes((Resolve-Path -LiteralPath $Path))
    $hasBom = $bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF
    $offset = $hasBom ? 3 : 0
    [pscustomobject]@{
        Text   = [System.Text.Encoding]::UTF8.GetString($bytes, $offset, $bytes.Length - $offset)
        HasBom = $hasBom
    }
}

function Write-TextFile {
    param([string]$Path, [string]$Text, [bool]$HasBom)
    [System.IO.File]::WriteAllText((Resolve-Path -LiteralPath $Path), $Text, [System.Text.UTF8Encoding]::new($HasBom))
}

function Resolve-UpstreamConflict {
    # Merges again with git merge-file --theirs, which keeps every non-overlapping fork change and
    # takes upstream's side only where both sides changed the same lines.
    param([string]$Path)

    $stageLine = @(Invoke-Git checkout-index --stage=all --temp -- $Path)[0]
    $stages = ($stageLine -split "`t")[0] -split ' '
    $base, $ours, $theirs = $stages | ForEach-Object { $_ -eq '.' ? $null : $_ }

    try {
        if (-not $theirs) {
            Invoke-Git rm -q --cached -- $Path | Out-Null
            Remove-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
            return
        }
        if (-not $ours) {
            # The fork deleted this file on purpose; keep it deleted.
            Invoke-Git rm -q --cached -- $Path | Out-Null
            Remove-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
            return
        }

        $merged = $theirs
        if ($base) {
            & git merge-file --theirs -q $ours $base $theirs 2>$null
            if ($LASTEXITCODE -eq 0) { $merged = $ours }
        }
        Copy-Item -LiteralPath $merged -Destination $Path -Force
        Invoke-Git add -- $Path | Out-Null
        # Re-checkout so the working tree gets the repository's line endings back
        Invoke-Git checkout -- $Path | Out-Null
    } finally {
        foreach ($tempFile in @($base, $ours, $theirs)) {
            if ($tempFile) { Remove-Item -LiteralPath $tempFile -Force -ErrorAction SilentlyContinue }
        }
    }
}

$forkBlockValues = foreach ($block in $forkBlocks) {
    $text = (& git show "HEAD:$($block.Path)" 2>$null) -join "`n"
    $match = [regex]::Match($text, $block.Pattern)
    if ($LASTEXITCODE -eq 0 -and $match.Success -and $match.Value -notmatch $upstreamBrandingPattern) {
        @{ Path = $block.Path; Pattern = $block.Pattern; Value = $match.Value }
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
$resolved = @()
if ($codeChanged) {
    $applyOutput = & git apply -3 --index --whitespace=nowarn $patchPath 2>&1
    $applyExit = $LASTEXITCODE
    $applyOutput | ForEach-Object { Write-Host $_ }
    if ($applyExit -ne 0) {
        $resolved = @(& git diff --name-only --diff-filter=U)
        if ($resolved.Count -eq 0) {
            throw "git apply failed without leaving conflicts to resolve."
        }
        foreach ($file in $resolved) {
            Write-Host "Resolving $file with upstream's side where both changed the same lines"
            Resolve-UpstreamConflict -Path $file
        }
    }
}
Remove-Item -LiteralPath $patchPath -Force

foreach ($block in $forkBlockValues) {
    if (-not (Test-Path -LiteralPath $block.Path)) { continue }
    $file = Read-TextFile -Path $block.Path
    $match = [regex]::Match($file.Text, $block.Pattern)
    if ($match.Success -and $match.Value -match $upstreamBrandingPattern) {
        $newline = $file.Text.Contains("`r`n") ? "`r`n" : "`n"
        $value = $block.Value -replace '\r?\n', $newline
        $updated = $file.Text.Substring(0, $match.Index) + $value + $file.Text.Substring($match.Index + $match.Length)
        Write-TextFile -Path $block.Path -Text $updated -HasBom $file.HasBom
        Invoke-Git add -- $block.Path | Out-Null
        Write-Host "Restored the fork's block in $($block.Path)"
    }
}

$brandedFiles = @(Invoke-Git ls-files -- @brandedPaths)
foreach ($path in $brandedFiles) {
    if (-not (Test-Path -LiteralPath $path)) { continue }
    $file = Read-TextFile -Path $path
    $updated = $file.Text
    foreach ($entry in $replacements.GetEnumerator()) {
        $updated = $updated.Replace($entry.Key, $entry.Value)
    }
    if ($updated -cne $file.Text) {
        Write-TextFile -Path $path -Text $updated -HasBom $file.HasBom
        Invoke-Git add -- $path | Out-Null
        Write-Host "Rebranded $path"
    }
}

# Anything left is upstream branding the replacements do not know, such as a new link. It is
# reported rather than fatal, so one new link does not hold back every later update.
$leftovers = @(& git grep -n -I -i -E $upstreamBrandingPattern -- @brandedPaths)
if ($leftovers.Count -gt 0) {
    Write-Warning "Upstream branding remains in $($leftovers.Count) line(s):"
    $leftovers | ForEach-Object { Write-Host $_ }
    if ($env:GITHUB_OUTPUT) {
        $delimiter = "EOF_$([guid]::NewGuid().ToString('N'))"
        Add-Content -LiteralPath $env:GITHUB_OUTPUT -Value "leftovers<<$delimiter", ($leftovers -join "`n"), $delimiter
    }
}

Set-Content -LiteralPath $markerPath -Value $newCommit -Encoding ascii
Invoke-Git add -- $markerPath | Out-Null

Set-SyncOutput -Name 'changed' -Value 'true'
Set-SyncOutput -Name 'code_changed' -Value ($codeChanged ? 'true' : 'false')
Set-SyncOutput -Name 'resolved' -Value ($resolved -join ' ')
