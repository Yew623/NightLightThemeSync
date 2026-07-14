[CmdletBinding()]
param(
    [ValidateRange(250, 10000)]
    [int]$PollMilliseconds = 750,

    [switch]$Once
)

$ErrorActionPreference = 'Stop'

$nightLightStatePath = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\CloudStore\Store\DefaultAccount\Current\default$windows.data.bluelightreduction.bluelightreductionstate\windows.data.bluelightreduction.bluelightreductionstate'
$themePath = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'

if (-not ('NightLightThemeSync.NativeMethods' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;

namespace NightLightThemeSync
{
    public static class NativeMethods
    {
        [DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        public static extern IntPtr SendMessageTimeout(
            IntPtr hWnd,
            uint message,
            UIntPtr wParam,
            string lParam,
            uint flags,
            uint timeout,
            out UIntPtr result);
    }
}
'@
}

function Get-NightLightEnabled {
    try {
        [byte[]]$data = (Get-ItemProperty -LiteralPath $nightLightStatePath -Name Data).Data
        if ($data.Length -lt 10) {
            return $null
        }

        # Locate the nested Bond CompactBinary payload instead of relying on a
        # fixed CloudStore-envelope offset. The active-state field is encoded
        # as 0x10,0x00 immediately after the second CB header. When the field
        # is absent, the Windows schema default is Night Light off.
        $header = [byte[]](0x43, 0x42, 0x01, 0x00)
        $innerHeaderIndex = -1
        for ($index = 4; $index -le $data.Length - $header.Length; $index++) {
            $matches = $true
            for ($headerIndex = 0; $headerIndex -lt $header.Length; $headerIndex++) {
                if ($data[$index + $headerIndex] -ne $header[$headerIndex]) {
                    $matches = $false
                    break
                }
            }

            if ($matches) {
                $innerHeaderIndex = $index
                break
            }
        }

        if ($innerHeaderIndex -lt 0) {
            return $null
        }

        $stateFieldIndex = $innerHeaderIndex + $header.Length
        if ($stateFieldIndex + 1 -ge $data.Length) {
            return $null
        }

        return ($data[$stateFieldIndex] -eq 0x10 -and $data[$stateFieldIndex + 1] -eq 0x00)
    }
    catch {
        return $null
    }
}

function Send-ThemeChangedNotification {
    $hwndBroadcast = [IntPtr]0xffff
    $wmSettingChange = 0x001A
    $smtoAbortIfHung = 0x0002

    foreach ($settingName in @('ImmersiveColorSet', 'WindowsThemeElement')) {
        [UIntPtr]$result = [UIntPtr]::Zero
        [void][NightLightThemeSync.NativeMethods]::SendMessageTimeout(
            $hwndBroadcast,
            $wmSettingChange,
            [UIntPtr]::Zero,
            $settingName,
            $smtoAbortIfHung,
            2000,
            [ref]$result)
    }
}

function Sync-ThemeToNightLight {
    $nightLightEnabled = Get-NightLightEnabled
    if ($null -eq $nightLightEnabled) {
        return
    }

    # Windows theme values use 0 for dark and 1 for light.
    $targetLightValue = if ($nightLightEnabled) { 0 } else { 1 }

    if (-not (Test-Path -LiteralPath $themePath)) {
        New-Item -Path $themePath -Force | Out-Null
    }

    $theme = Get-ItemProperty -LiteralPath $themePath -ErrorAction SilentlyContinue
    $appsMismatch = $theme.AppsUseLightTheme -ne $targetLightValue
    $systemMismatch = $theme.SystemUsesLightTheme -ne $targetLightValue

    if ($appsMismatch -or $systemMismatch) {
        Set-ItemProperty -LiteralPath $themePath -Name AppsUseLightTheme -Type DWord -Value $targetLightValue
        Set-ItemProperty -LiteralPath $themePath -Name SystemUsesLightTheme -Type DWord -Value $targetLightValue
        Send-ThemeChangedNotification
    }
}

$createdNew = $false
$mutexName = 'Local\NightLightThemeSync_' + [System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value
$mutex = [System.Threading.Mutex]::new($true, $mutexName, [ref]$createdNew)

if (-not $createdNew) {
    $mutex.Dispose()
    exit 0
}

try {
    do {
        Sync-ThemeToNightLight
        if ($Once) {
            break
        }
        Start-Sleep -Milliseconds $PollMilliseconds
    } while ($true)
}
finally {
    [void]$mutex.ReleaseMutex()
    $mutex.Dispose()
}
