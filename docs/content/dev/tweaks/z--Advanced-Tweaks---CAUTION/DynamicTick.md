---
title: "Dynamic Tick - Disable"
description: ""
---

```json {filename="config/tweaks.json",linenos=inline,linenostart=1291}
  "WPFTweaksDynamicTick": {
    "Content": "Dynamic Tick - Disable",
    "Description": "Keeps the Windows timer tick regular instead of skipping ticks while idle (bcdedit disabledynamictick), which can lower timer latency in games. Uses slightly more power, so it is not recommended for laptops on battery. If BitLocker is on, it is suspended until the next restart so the boot change does not ask for the recovery key. Restart required. Undo restores the Windows default.",
    "category": "z__Advanced Tweaks - CAUTION",
    "panel": "1",
    "InvokeScript": [
      "Set-WinUtilDynamicTick"
    ],
    "UndoScript": [
      "Set-WinUtilDynamicTick -Undo"
    ],
```
