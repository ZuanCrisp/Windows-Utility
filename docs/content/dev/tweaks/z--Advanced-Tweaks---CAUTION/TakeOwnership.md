---
title: "Take Ownership Context Menu - Enable"
description: ""
---

```json {filename="config/tweaks.json",linenos=inline,linenostart=1179}
  "WPFTweaksTakeOwnership": {
    "Content": "Take Ownership Context Menu - Enable",
    "Description": "Adds \"Take Ownership\" to the right-click menu for files and folders. It makes the Administrators group the owner with full control, for files Windows refuses to change. Undo removes the menu entry; ownership that was already taken is not reverted.",
    "category": "z__Advanced Tweaks - CAUTION",
    "panel": "1",
    "InvokeScript": [
      "Set-WinUtilTakeOwnershipMenu"
    ],
    "UndoScript": [
      "Set-WinUtilTakeOwnershipMenu -Undo"
    ],
```
