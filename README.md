# Night Light Theme Sync

This utility keeps the Windows theme strictly bound to Night Light:

- Night Light on: dark app and system theme.
- Night Light off: light app and system theme.

The watcher checks both Night Light and the current theme every 750 ms. If either
theme value is changed independently, it is restored to the value required by
Night Light. Theme changes are broadcast to open Windows applications.

Night Light is read from its current-user CloudStore state. The parser locates
the nested state payload structurally and fails without changing the theme if an
unknown future data layout is encountered.

`Install-NightLightThemeSync.ps1` registers the watcher as a hidden, current-user
scheduled task at logon and disables Legion Zone's overlapping OLED/theme control.
The task runs `Start-NightLightThemeSync.vbs` through the windowless `wscript.exe`
host, so Windows Terminal and PowerShell do not appear on the taskbar at sign-in.
`Uninstall-NightLightThemeSync.ps1` stops and removes the task.

For a one-time synchronization without installing the task:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\NightLightThemeSync.ps1 -Once
```
