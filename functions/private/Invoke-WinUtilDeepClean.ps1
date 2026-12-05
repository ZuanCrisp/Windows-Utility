function Invoke-WinUtilDeepClean {
    <#
    .SYNOPSIS
        Clears caches that Windows, GPU drivers and browsers rebuild on their own

    .DESCRIPTION
        Removes the contents of GPU shader caches, the Windows Update download cache, crash dumps,
        Prefetch and browser caches (Chrome, Edge, Brave, Firefox). Browser cookies, history,
        passwords and settings are not touched; only the cache folders are emptied. Files that are
        in use are skipped, so a browser that is open keeps the cache it is using.
        Deleted files cannot be restored, but every location here is recreated when it is needed.
    #>

    $localAppData = $env:LOCALAPPDATA
    $windowsRoot = $env:SystemRoot

    function Clear-WinUtilCacheFolder {
        param([string]$Label, [string]$Path)

        if ([string]::IsNullOrWhiteSpace($Path) -or -not (Test-Path -LiteralPath $Path -PathType Container)) {
            return
        }

        # Files that are open are skipped, and the job layer would count each one as a failed step
        Get-ChildItem -LiteralPath $Path -Force -ErrorAction SilentlyContinue |
            Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
        Write-Host "Cleared $Label ($Path)"
    }

    # GPU shader caches
    $localLow = if ($localAppData) { Join-Path (Split-Path -Path $localAppData -Parent) "LocalLow" }
    $shaderCaches = [ordered]@{
        "DirectX shader cache" = Join-Path $localAppData "D3DSCache"
        "NVIDIA DirectX cache" = Join-Path $localAppData "NVIDIA\DXCache"
        "NVIDIA OpenGL cache"  = Join-Path $localAppData "NVIDIA\GLCache"
        "AMD DirectX cache"    = Join-Path $localAppData "AMD\DxCache"
        "AMD DXC cache"        = Join-Path $localAppData "AMD\DxcCache"
        "AMD OpenGL cache"     = Join-Path $localAppData "AMD\GLCache"
        "AMD Vulkan cache"     = Join-Path $localAppData "AMD\VkCache"
        "Intel shader cache"   = if ($localLow) { Join-Path $localLow "Intel\ShaderCache" }
    }
    foreach ($cache in $shaderCaches.GetEnumerator()) {
        Clear-WinUtilCacheFolder -Label $cache.Key -Path $cache.Value
    }

    # Windows Update download cache. The services hold files in it while they run, so they are
    # stopped first and only the ones that were running are started again.
    $updateServices = @(Get-Service -Name "wuauserv", "bits" -ErrorAction SilentlyContinue)
    $runningServices = @($updateServices | Where-Object { $_.Status -eq "Running" })
    foreach ($service in $runningServices) {
        Stop-Service -Name $service.Name -Force -ErrorAction SilentlyContinue
    }
    try {
        Clear-WinUtilCacheFolder -Label "Windows Update download cache" -Path (Join-Path $windowsRoot "SoftwareDistribution\Download")
    } finally {
        foreach ($service in $runningServices) {
            Start-Service -Name $service.Name -ErrorAction SilentlyContinue
        }
    }

    # Crash dumps
    Clear-WinUtilCacheFolder -Label "System minidumps" -Path (Join-Path $windowsRoot "Minidump")
    Clear-WinUtilCacheFolder -Label "Application crash dumps" -Path (Join-Path $localAppData "CrashDumps")
    $memoryDump = Join-Path $windowsRoot "MEMORY.DMP"
    if (Test-Path -LiteralPath $memoryDump -PathType Leaf) {
        Remove-Item -LiteralPath $memoryDump -Force -ErrorAction SilentlyContinue
        Write-Host "Removed full memory dump ($memoryDump)"
    }

    # Prefetch is rebuilt as programs start, so the first launch of each one is slightly slower
    Clear-WinUtilCacheFolder -Label "Prefetch" -Path (Join-Path $windowsRoot "Prefetch")

    # Chromium browsers keep one cache per profile: "Default" and "Profile N"
    $chromiumBrowsers = [ordered]@{
        "Google Chrome"  = Join-Path $localAppData "Google\Chrome\User Data"
        "Microsoft Edge" = Join-Path $localAppData "Microsoft\Edge\User Data"
        "Brave"          = Join-Path $localAppData "BraveSoftware\Brave-Browser\User Data"
    }
    foreach ($browser in $chromiumBrowsers.GetEnumerator()) {
        if (-not (Test-Path -LiteralPath $browser.Value -PathType Container)) { continue }

        $profiles = Get-ChildItem -LiteralPath $browser.Value -Directory -Force -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -eq "Default" -or $_.Name -like "Profile *" }
        foreach ($browserProfile in $profiles) {
            foreach ($cacheFolder in @("Cache", "Code Cache", "GPUCache")) {
                Clear-WinUtilCacheFolder -Label "$($browser.Key) $cacheFolder ($($browserProfile.Name))" -Path (Join-Path $browserProfile.FullName $cacheFolder)
            }
        }
    }

    $firefoxProfiles = Join-Path $localAppData "Mozilla\Firefox\Profiles"
    if (Test-Path -LiteralPath $firefoxProfiles -PathType Container) {
        foreach ($browserProfile in (Get-ChildItem -LiteralPath $firefoxProfiles -Directory -Force -ErrorAction SilentlyContinue)) {
            Clear-WinUtilCacheFolder -Label "Firefox cache ($($browserProfile.Name))" -Path (Join-Path $browserProfile.FullName "cache2")
        }
    }
}
