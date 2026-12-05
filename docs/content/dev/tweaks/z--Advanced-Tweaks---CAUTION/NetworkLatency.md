---
title: "Network Latency - Optimize"
description: ""
---

```json {filename="config/tweaks.json",linenos=inline,linenostart=1269}
  "WPFTweaksNetworkLatency": {
    "Content": "Network Latency - Optimize",
    "Description": "Disables Nagle's algorithm on every network interface (TcpAckFrequency and TCPNoDelay) and turns off multimedia network throttling (NetworkThrottlingIndex 0xFFFFFFFF). Can lower latency in online games at the cost of slightly more network overhead. Undo returns both to the Windows defaults.",
    "category": "z__Advanced Tweaks - CAUTION",
    "panel": "1",
    "registry": [
      {
        "Path": "HKLM:\\SOFTWARE\\Microsoft\\Windows NT\\CurrentVersion\\Multimedia\\SystemProfile",
        "Name": "NetworkThrottlingIndex",
        "Value": "-1",
        "Type": "DWord",
        "OriginalValue": "10"
      }
    ],
    "InvokeScript": [
      "Set-WinUtilNagleAlgorithm"
    ],
    "UndoScript": [
      "Set-WinUtilNagleAlgorithm -Undo"
    ],
```

## Registry Changes

Applications and System Components store and retrieve configuration data to modify Windows settings, so we can use the registry to change many settings in one place.

You can find information about the registry on [Wikipedia](https://en.wikipedia.org/wiki/Windows_Registry) and [Microsoft's Website](https://learn.microsoft.com/en-us/windows/win32/sysinfo/registry).
