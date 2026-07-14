[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$taskName = 'Night Light Theme Sync'

$task = Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
if ($null -ne $task) {
    Stop-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
    Unregister-ScheduledTask -TaskName $taskName -Confirm:$false
    Write-Output "Removed scheduled task: $taskName"
}
else {
    Write-Output "Scheduled task was not installed: $taskName"
}
