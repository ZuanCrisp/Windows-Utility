BeforeAll {
    $repoRoot = Split-Path $PSScriptRoot -Parent
    . (Join-Path $repoRoot 'functions/private/Set-WinUtilTakeOwnershipMenu.ps1')
    $script:isWindowsHost = [Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT
    $script:tweaks = Get-Content (Join-Path $repoRoot 'config/tweaks.json') -Raw | ConvertFrom-Json
}

Describe 'Take Ownership tweak configuration' {
    It 'applies and undoes through Set-WinUtilTakeOwnershipMenu' {
        $tweak = $script:tweaks.WPFTweaksTakeOwnership
        @($tweak.InvokeScript) | Should -Be @('Set-WinUtilTakeOwnershipMenu')
        @($tweak.UndoScript) | Should -Be @('Set-WinUtilTakeOwnershipMenu -Undo')
    }
}

Describe 'Set-WinUtilTakeOwnershipMenu' -Skip:(-not $script:isWindowsHost) {
    BeforeEach {
        $script:scratchName = "Software\WinUtilPesterTakeOwnership-$([guid]::NewGuid())"
        $script:root = [Microsoft.Win32.Registry]::CurrentUser.CreateSubKey($script:scratchName)
        Mock Write-Host {}
        Mock Write-Warning {}
    }

    AfterEach {
        $script:root.Dispose()
        [Microsoft.Win32.Registry]::CurrentUser.DeleteSubKeyTree($script:scratchName, $false)
    }

    It 'adds an elevated verb for files and folders that grants Administrators by SID' {
        Set-WinUtilTakeOwnershipMenu -ClassesRoot $script:root

        foreach ($path in @('*\shell\runas', 'Directory\shell\runas')) {
            $verb = $script:root.OpenSubKey($path)
            $verb | Should -Not -BeNullOrEmpty
            $verb.GetValue('') | Should -Be 'Take Ownership'
            $verb.GetValue('WinUtilTakeOwnership') | Should -Be 1
            $verb.GetValueNames() | Should -Contain 'HasLUAShield'
            $command = $verb.OpenSubKey('command')
            $command.GetValue('') | Should -Match 'takeown /f "%1"'
            $command.GetValue('') | Should -Match '\*S-1-5-32-544:F'
            $command.GetValue('IsolatedCommand') | Should -Be $command.GetValue('')
            $command.Dispose()
            $verb.Dispose()
        }
    }

    It 'removes only the verbs it added' {
        $foreign = $script:root.CreateSubKey('Directory\shell\runas')
        $foreign.SetValue('', 'Other program')
        $foreign.Dispose()

        Set-WinUtilTakeOwnershipMenu -ClassesRoot $script:root
        Should -Invoke Write-Warning -Times 1 -Exactly
        $script:root.OpenSubKey('Directory\shell\runas').GetValue('') | Should -Be 'Other program'

        Set-WinUtilTakeOwnershipMenu -ClassesRoot $script:root -Undo

        $script:root.OpenSubKey('*\shell\runas') | Should -BeNullOrEmpty
        $script:root.OpenSubKey('Directory\shell\runas').GetValue('') | Should -Be 'Other program'
    }

    It 'does nothing on undo when the menu was never added' {
        { Set-WinUtilTakeOwnershipMenu -ClassesRoot $script:root -Undo } | Should -Not -Throw
        $script:root.OpenSubKey('*\shell\runas') | Should -BeNullOrEmpty
    }
}
