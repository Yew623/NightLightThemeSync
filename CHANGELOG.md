# Changelog

## 2026-07-10

### Silent startup

**Install-NightLightThemeSync.ps1** now starts the watcher through
`Start-NightLightThemeSync.vbs` and the GUI-subsystem `wscript.exe` host.

- **Problem:** Starting `powershell.exe` directly from an interactive logon task
  allowed the Windows 11 default terminal host to create a visible Windows
  Terminal window, even with `-WindowStyle Hidden`.
- **Fix:** The scheduled task now starts `wscript.exe //B //Nologo`. The VBScript
  launcher starts PowerShell with window style `0`, waits for the watcher, and
  returns its exit code.
- **Lifecycle:** Waiting for PowerShell keeps the launcher inside the scheduled
  task's process lifetime, so stopping the task also stops the watcher.
- **Reliability:** The task now has no execution time limit and retries up to
  three times at one-minute intervals if the watcher exits unexpectedly.

### Explicit task enablement

**Install-NightLightThemeSync.ps1** explicitly calls `Enable-ScheduledTask`.

- **Problem:** After installation, the task's `Enabled` CIM property was left in
  an indeterminate/empty state on this machine. Although `State` reported
  `Ready`, the task did not reliably trigger at logon.
- **Fix:** `Enable-ScheduledTask -TaskName $taskName` runs after registration.
- **Side effect:** None. Enabling an already-enabled task is idempotent.

### Diagnosis notes

1. Task exit code `3221225786` (`0xC000013A`, `STATUS_CONTROL_C_EXIT`) means the
   prior watcher was terminated during logoff or shutdown. A new logon starts a
   fresh instance.
2. `NumberOfMissedRuns: 0` means the logon trigger has not been missed.
3. `LogonType: InteractiveToken` means the task runs after this user signs in,
   not before sign-in at system boot.

### Verification

```powershell
Get-ScheduledTask -TaskName 'Night Light Theme Sync' |
    Select-Object State, @{n='Execute';e={$_.Actions.Execute}},
        @{n='Arguments';e={$_.Actions.Arguments}}

Get-ScheduledTaskInfo -TaskName 'Night Light Theme Sync' |
    Select-Object LastRunTime, LastTaskResult, NumberOfMissedRuns
```

The action should execute `wscript.exe`, and no Windows Terminal window should
appear when the task starts.
