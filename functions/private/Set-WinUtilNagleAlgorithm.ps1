function Set-WinUtilNagleAlgorithm {
    <#
    .SYNOPSIS
        Disables or restores Nagle's algorithm on every network interface

    .DESCRIPTION
        Sets TcpAckFrequency and TCPNoDelay to 1 under each TCP/IP interface key, so small packets
        are sent and acknowledged at once instead of being batched. Undo removes both values,
        which is the Windows default.

    .PARAMETER Undo
        Removes the values and returns to the Windows default

    .PARAMETER InterfacesPath
        Registry path of the TCP/IP interface keys. Tests pass a scratch path.
    #>
    param(
        [switch]$Undo,
        [string]$InterfacesPath = "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces"
    )

    $interfaces = @(Get-ChildItem -LiteralPath $InterfacesPath -ErrorAction Stop)
    foreach ($interface in $interfaces) {
        foreach ($name in @("TcpAckFrequency", "TCPNoDelay")) {
            if ($Undo) {
                Remove-ItemProperty -LiteralPath $interface.PSPath -Name $name -ErrorAction SilentlyContinue
            } else {
                Set-ItemProperty -LiteralPath $interface.PSPath -Name $name -Value 1 -Type DWord -ErrorAction Stop
            }
        }
    }

    $action = if ($Undo) { "Restored" } else { "Disabled" }
    Write-Host "$action Nagle's algorithm on $($interfaces.Count) network interface(s)"
}
