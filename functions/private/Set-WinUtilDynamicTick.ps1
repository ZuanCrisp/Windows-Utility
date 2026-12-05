function Set-WinUtilDynamicTick {
    <#
    .SYNOPSIS
        Disables or restores the Windows dynamic timer tick

    .DESCRIPTION
        With dynamic tick the kernel skips timer interrupts while the system is idle to save
        power. Disabling it keeps the tick regular, which can lower timer latency in games at the
        cost of some battery life. The change is a boot setting and takes effect after a restart.
        Undo deletes the setting, which is the Windows default.

        Changing a boot setting while BitLocker protects the system drive can make the next start
        ask for the recovery key, so protection is suspended until the next restart first.
    #>
    param([switch]$Undo)

    try {
        $bitLockerVolume = Get-BitLockerVolume -MountPoint $env:SystemDrive -ErrorAction Stop
        if ([string]$bitLockerVolume.ProtectionStatus -eq "On") {
            Suspend-BitLocker -MountPoint $env:SystemDrive -RebootCount 1 -ErrorAction Stop | Out-Null
            Write-Host "Suspended BitLocker on $($env:SystemDrive) until the next restart so the boot setting change does not trigger recovery"
        }
    } catch [System.Management.Automation.CommandNotFoundException] {
        # Editions without the BitLocker module cannot have BitLocker enabled
        Write-Host "BitLocker is not available on this edition; no suspension needed"
    }

    if ($Undo) {
        $output = & bcdedit.exe /deletevalue disabledynamictick 2>&1
    } else {
        $output = & bcdedit.exe /set disabledynamictick yes 2>&1
    }

    if ($LASTEXITCODE -ne 0) {
        if (-not $Undo) {
            throw "bcdedit failed with exit code $LASTEXITCODE`: $output"
        }
        # Deleting a value that is not set fails, and that is already the requested state
        Write-Host "bcdedit reported: $output"
    }

    $state = if ($Undo) { "restored to the Windows default" } else { "disabled" }
    Write-Host "Dynamic tick $state. Restart Windows for the change to take effect."
}
