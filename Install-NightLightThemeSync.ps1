[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'

$taskName = 'Night Light Theme Sync'
$watcherPath = Join-Path $PSScriptRoot 'NightLightThemeSync.ps1'
$launcherPath = Join-Path $PSScriptRoot 'Start-NightLightThemeSync.vbs'
$wscriptPath = Join-Path $env:SystemRoot 'System32\wscript.exe'
$currentUser = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name

if (-not (Test-Path -LiteralPath $watcherPath)) {
    throw "Watcher script not found: $watcherPath"
}

if (-not (Test-Path -LiteralPath $launcherPath)) {
    throw "Silent launcher not found: $launcherPath"
}

# Disable Legion Zone's overlapping OLED/theme controller when it exists.
$legionPath = 'HKCU:\Software\Lenovo\SmartEngine\modules\F2026'
if (Test-Path -LiteralPath $legionPath) {
    Set-ItemProperty -LiteralPath $legionPath -Name all -Type DWord -Value 0
    Set-ItemProperty -LiteralPath $legionPath -Name default_dark_Mode -Type DWord -Value 0
}

$arguments = '//B //Nologo "{0}"' -f $launcherPath
$action = New-ScheduledTaskAction -Execute $wscriptPath -Argument $arguments
$trigger = New-ScheduledTaskTrigger -AtLogOn -User $currentUser
$principal = New-ScheduledTaskPrincipal -UserId $currentUser -LogonType Interactive -RunLevel Limited
$settings = New-ScheduledTaskSettingsSet `
    -AllowStartIfOnBatteries `
    -DontStopIfGoingOnBatteries `
    -StartWhenAvailable `
    -MultipleInstances IgnoreNew `
    -ExecutionTimeLimit ([TimeSpan]::Zero) `
    -RestartCount 3 `
    -RestartInterval (New-TimeSpan -Minutes 1)

# Stop the old watcher before replacing its task definition. This also avoids
# leaving a console-hosted instance behind when upgrading from an older install.
Stop-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue

Register-ScheduledTask `
    -TaskName $taskName `
    -Description 'Keep Windows dark theme strictly synchronized with Night Light.' `
    -Action $action `
    -Trigger $trigger `
    -Principal $principal `
    -Settings $settings `
    -Force | Out-Null

# Explicitly enable the task to guard against edge cases where the
# CIM provider leaves the Enabled property in an indeterminate state.
Enable-ScheduledTask -TaskName $taskName | Out-Null

Start-ScheduledTask -TaskName $taskName

Write-Output "Installed and started scheduled task: $taskName"
