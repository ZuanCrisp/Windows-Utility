---
title: "Deep Clean - Run"
description: ""
---

```json {filename="config/tweaks.json",linenos=inline,linenostart=1221}
  "WPFTweaksDeepClean": {
    "Content": "Deep Clean - Run",
    "Description": "Empties GPU shader caches, the Windows Update download cache, crash dumps, Prefetch and browser caches (Chrome, Edge, Brave, Firefox). Cookies, history and passwords are kept. Deleted files cannot be restored, but Windows, drivers and browsers rebuild these caches automatically. Close your browsers first for a complete clean.",
    "category": "Essential Tweaks",
    "panel": "1",
    "InvokeScript": [
      "Invoke-WinUtilDeepClean"
    ],
```
