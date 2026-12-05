function Set-WinUtilTakeOwnershipMenu {
    <#
    .SYNOPSIS
        Adds or removes the "Take Ownership" entry in the File Explorer right-click menu

    .DESCRIPTION
        The entry is registered as the "runas" verb so Windows elevates it, for files and for
        folders. Each key WinUtil creates carries a marker value. A "runas" verb that another
        program registered has no marker, so applying leaves it in place and undo never removes it.

    .PARAMETER Undo
        Removes the entries WinUtil added

    .PARAMETER ClassesRoot
        Registry key the verbs are written under. Defaults to HKLM\SOFTWARE\Classes; tests pass a
        scratch key.
    #>
    param(
        [switch]$Undo,
        [Microsoft.Win32.RegistryKey]$ClassesRoot
    )

    $markerName = 'WinUtilTakeOwnership'
    $administratorsSid = '*S-1-5-32-544'
    $targets = @(
        @{
            Path = '*\shell\runas'
            Command = "cmd.exe /c takeown /f `"%1`" && icacls `"%1`" /grant ${administratorsSid}:F"
        }
        @{
            Path = 'Directory\shell\runas'
            Command = "cmd.exe /c takeown /f `"%1`" /r /d y && icacls `"%1`" /grant ${administratorsSid}:F /t /c /q"
        }
    )

    $ownsRoot = $false
    if ($null -eq $ClassesRoot) {
        $ClassesRoot = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey('SOFTWARE\Classes', $true)
        $ownsRoot = $true
    }

    try {
        foreach ($target in $targets) {
            $existing = $ClassesRoot.OpenSubKey($target.Path)
            $ownedByWinUtil = $false
            if ($null -ne $existing) {
                $ownedByWinUtil = $null -ne $existing.GetValue($markerName)
                $existing.Dispose()
            }

            if ($Undo) {
                if ($ownedByWinUtil) {
                    $ClassesRoot.DeleteSubKeyTree($target.Path)
                    Write-Host "Removed Take Ownership from $($target.Path)"
                }
                continue
            }

            if ($null -ne $existing -and -not $ownedByWinUtil) {
                Write-Warning "$($target.Path) is already registered by another program and was left unchanged."
                continue
            }

            $verbKey = $ClassesRoot.CreateSubKey($target.Path)
            try {
                $verbKey.SetValue('', 'Take Ownership')
                $verbKey.SetValue('HasLUAShield', '')
                $verbKey.SetValue('NoWorkingDirectory', '')
                $verbKey.SetValue($markerName, 1, [Microsoft.Win32.RegistryValueKind]::DWord)

                $commandKey = $verbKey.CreateSubKey('command')
                try {
                    $commandKey.SetValue('', $target.Command)
                    $commandKey.SetValue('IsolatedCommand', $target.Command)
                } finally {
                    $commandKey.Dispose()
                }
            } finally {
                $verbKey.Dispose()
            }
            Write-Host "Added Take Ownership to $($target.Path)"
        }
    } finally {
        if ($ownsRoot) {
            $ClassesRoot.Dispose()
        }
    }
}
