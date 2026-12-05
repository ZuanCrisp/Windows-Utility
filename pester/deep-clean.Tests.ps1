BeforeAll {
    $repoRoot = Split-Path $PSScriptRoot -Parent
    . (Join-Path $repoRoot 'functions/private/Invoke-WinUtilDeepClean.ps1')
    $script:tweaks = Get-Content (Join-Path $repoRoot 'config/tweaks.json') -Raw | ConvertFrom-Json

    # Service cmdlets only exist on Windows; Mock needs a command to replace
    $stubs = @{
        'Get-Service'   = { param([string[]]$Name, $ErrorAction) }
        'Stop-Service'  = { param([string[]]$Name, [switch]$Force, $ErrorAction) }
        'Start-Service' = { param([string[]]$Name, $ErrorAction) }
    }
    foreach ($stub in $stubs.GetEnumerator()) {
        if (-not (Get-Command $stub.Key -ErrorAction SilentlyContinue)) {
            Set-Item -Path "function:global:$($stub.Key)" -Value $stub.Value
        }
    }

    function New-TestFile {
        param([string]$Path)
        $null = New-Item -ItemType Directory -Path (Split-Path $Path -Parent) -Force
        Set-Content -LiteralPath $Path -Value 'data'
    }
}

Describe 'Deep Clean tweak configuration' {
    It 'runs Invoke-WinUtilDeepClean and has no undo' {
        $tweak = $script:tweaks.WPFTweaksDeepClean
        @($tweak.InvokeScript) | Should -Be @('Invoke-WinUtilDeepClean')
        $tweak.PSObject.Properties.Name | Should -Not -Contain 'UndoScript'
    }
}

Describe 'Invoke-WinUtilDeepClean' {
    BeforeEach {
        $script:previousLocalAppData = $env:LOCALAPPDATA
        $script:previousSystemRoot = $env:SystemRoot
        $env:LOCALAPPDATA = Join-Path $TestDrive 'Users\Test\AppData\Local'
        $env:SystemRoot = Join-Path $TestDrive 'Windows'

        Mock Write-Host {}
        Mock Get-Service {
            @(
                [pscustomobject]@{ Name = 'wuauserv'; Status = 'Running' }
                [pscustomobject]@{ Name = 'bits'; Status = 'Stopped' }
            )
        }
        Mock Stop-Service {}
        Mock Start-Service {}
    }

    AfterEach {
        $env:LOCALAPPDATA = $script:previousLocalAppData
        $env:SystemRoot = $script:previousSystemRoot
    }

    It 'empties cache folders and keeps the folders and browser profile data' {
        $local = $env:LOCALAPPDATA
        $windows = $env:SystemRoot
        $cacheFiles = @(
            "$local\D3DSCache\shader.bin"
            "$local\NVIDIA\DXCache\nv.bin"
            "$local\AMD\VkCache\vk.bin"
            "$windows\SoftwareDistribution\Download\update.cab"
            "$windows\Minidump\crash.dmp"
            "$local\CrashDumps\app.dmp"
            "$windows\Prefetch\APP.pf"
            "$local\Google\Chrome\User Data\Default\Cache\Cache_Data\f_000001"
            "$local\Microsoft\Edge\User Data\Profile 1\Code Cache\js\index"
            "$local\Mozilla\Firefox\Profiles\abc.default\cache2\entries\1"
        )
        $keptFiles = @(
            "$local\Google\Chrome\User Data\Default\Cookies"
            "$local\Google\Chrome\User Data\Default\History"
            "$local\Mozilla\Firefox\Profiles\abc.default\places.sqlite"
            "$windows\SoftwareDistribution\DataStore\DataStore.edb"
        )
        foreach ($file in $cacheFiles + $keptFiles) { New-TestFile -Path $file }
        New-TestFile -Path "$windows\MEMORY.DMP"

        Invoke-WinUtilDeepClean

        foreach ($file in $cacheFiles) { Test-Path -LiteralPath $file | Should -BeFalse -Because $file }
        foreach ($file in $keptFiles) { Test-Path -LiteralPath $file | Should -BeTrue -Because $file }
        Test-Path -LiteralPath "$windows\MEMORY.DMP" | Should -BeFalse
        Test-Path -LiteralPath "$local\D3DSCache" -PathType Container | Should -BeTrue
        Test-Path -LiteralPath "$windows\Prefetch" -PathType Container | Should -BeTrue
    }

    It 'restarts only the update services that were running' {
        Invoke-WinUtilDeepClean

        Should -Invoke Stop-Service -Times 1 -Exactly -ParameterFilter { $Name -eq 'wuauserv' }
        Should -Invoke Start-Service -Times 1 -Exactly -ParameterFilter { $Name -eq 'wuauserv' }
        Should -Invoke Stop-Service -Times 0 -Exactly -ParameterFilter { $Name -eq 'bits' }
        Should -Invoke Start-Service -Times 0 -Exactly -ParameterFilter { $Name -eq 'bits' }
    }

    It 'skips locations that do not exist' {
        { Invoke-WinUtilDeepClean } | Should -Not -Throw
    }
}
