BeforeAll {
    $repoRoot = Split-Path $PSScriptRoot -Parent
    . (Join-Path $repoRoot 'functions/private/Set-WinUtilNagleAlgorithm.ps1')
    . (Join-Path $repoRoot 'functions/private/Set-WinUtilDynamicTick.ps1')
    $script:tweaks = Get-Content (Join-Path $repoRoot 'config/tweaks.json') -Raw | ConvertFrom-Json

    # BitLocker cmdlets only exist on Windows; Mock needs a command to replace
    $stubs = @{
        'Get-BitLockerVolume' = { param([string[]]$MountPoint, $ErrorAction) }
        'Suspend-BitLocker'   = { param([string[]]$MountPoint, [int]$RebootCount, $ErrorAction) }
    }
    foreach ($stub in $stubs.GetEnumerator()) {
        if (-not (Get-Command $stub.Key -ErrorAction SilentlyContinue)) {
            Set-Item -Path "function:global:$($stub.Key)" -Value $stub.Value
        }
    }
    # The registry provider adds -Type to Set-ItemProperty only on Windows
    $script:isWindowsHost = [Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT

    function bcdedit.exe {
        $script:bcdeditArguments = @($args)
        $global:LASTEXITCODE = $script:bcdeditExitCode
        'bcdedit output'
    }
}

Describe 'Latency tweak configuration' {
    It 'resets network throttling to the Windows default on undo' {
        $tweak = $script:tweaks.WPFTweaksNetworkLatency
        $tweak.registry.Name | Should -Be 'NetworkThrottlingIndex'
        $tweak.registry.Value | Should -Be '-1'
        $tweak.registry.OriginalValue | Should -Be '10'
        @($tweak.InvokeScript) | Should -Be @('Set-WinUtilNagleAlgorithm')
        @($tweak.UndoScript) | Should -Be @('Set-WinUtilNagleAlgorithm -Undo')
    }

    It 'applies and undoes dynamic tick through Set-WinUtilDynamicTick' {
        $tweak = $script:tweaks.WPFTweaksDynamicTick
        @($tweak.InvokeScript) | Should -Be @('Set-WinUtilDynamicTick')
        @($tweak.UndoScript) | Should -Be @('Set-WinUtilDynamicTick -Undo')
    }
}

Describe 'Set-WinUtilNagleAlgorithm' {
    BeforeEach {
        Mock Write-Host {}
        Mock Get-ChildItem {
            @(
                [pscustomobject]@{ PSPath = 'Interfaces\{one}' }
                [pscustomobject]@{ PSPath = 'Interfaces\{two}' }
            )
        }
        Mock Set-ItemProperty {}
        Mock Remove-ItemProperty {}
    }

    It 'sets TcpAckFrequency and TCPNoDelay to 1 on every interface' -Skip:(-not $script:isWindowsHost) {
        Set-WinUtilNagleAlgorithm -InterfacesPath 'Interfaces'

        foreach ($interface in @('Interfaces\{one}', 'Interfaces\{two}')) {
            foreach ($name in @('TcpAckFrequency', 'TCPNoDelay')) {
                Should -Invoke Set-ItemProperty -Times 1 -Exactly -ParameterFilter {
                    $LiteralPath -eq $interface -and $Name -eq $name -and $Value -eq 1 -and $Type -eq 'DWord'
                }
            }
        }
        Should -Invoke Remove-ItemProperty -Times 0 -Exactly
    }

    It 'removes both values on undo' {
        Set-WinUtilNagleAlgorithm -InterfacesPath 'Interfaces' -Undo

        Should -Invoke Remove-ItemProperty -Times 4 -Exactly
        Should -Invoke Set-ItemProperty -Times 0 -Exactly
    }
}

Describe 'Set-WinUtilDynamicTick' {
    BeforeEach {
        $script:bcdeditExitCode = 0
        $script:bcdeditArguments = $null
        Mock Write-Host {}
        Mock Get-BitLockerVolume { [pscustomobject]@{ ProtectionStatus = 'Off' } }
        Mock Suspend-BitLocker {}
    }

    It 'disables dynamic tick' {
        Set-WinUtilDynamicTick

        $script:bcdeditArguments | Should -Be @('/set', 'disabledynamictick', 'yes')
        Should -Invoke Suspend-BitLocker -Times 0 -Exactly
    }

    It 'deletes the setting on undo' {
        Set-WinUtilDynamicTick -Undo

        $script:bcdeditArguments | Should -Be @('/deletevalue', 'disabledynamictick')
    }

    It 'suspends BitLocker for one restart before changing the boot setting' {
        Mock Get-BitLockerVolume { [pscustomobject]@{ ProtectionStatus = 'On' } }

        Set-WinUtilDynamicTick

        Should -Invoke Suspend-BitLocker -Times 1 -Exactly -ParameterFilter { $RebootCount -eq 1 }
    }

    It 'does not change the boot setting when BitLocker state cannot be read' {
        Mock Get-BitLockerVolume { throw 'Access denied' }

        { Set-WinUtilDynamicTick } | Should -Throw
        $script:bcdeditArguments | Should -BeNullOrEmpty
    }

    It 'continues on editions without the BitLocker module' {
        Mock Get-BitLockerVolume { throw [System.Management.Automation.CommandNotFoundException]::new('Get-BitLockerVolume') }

        Set-WinUtilDynamicTick

        $script:bcdeditArguments | Should -Be @('/set', 'disabledynamictick', 'yes')
    }

    It 'fails when bcdedit cannot apply the setting' {
        $script:bcdeditExitCode = 1

        { Set-WinUtilDynamicTick } | Should -Throw '*exit code 1*'
    }

    It 'treats an undo of a setting that is not present as done' {
        $script:bcdeditExitCode = 1

        { Set-WinUtilDynamicTick -Undo } | Should -Not -Throw
    }
}
