Option Explicit

Dim fileSystem
Dim shell
Dim scriptDirectory
Dim watcherPath
Dim powershellPath
Dim quote
Dim command
Dim exitCode

Set fileSystem = CreateObject("Scripting.FileSystemObject")
Set shell = CreateObject("WScript.Shell")

scriptDirectory = fileSystem.GetParentFolderName(WScript.ScriptFullName)
watcherPath = fileSystem.BuildPath(scriptDirectory, "NightLightThemeSync.ps1")
powershellPath = shell.ExpandEnvironmentStrings("%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe")
quote = Chr(34)

command = quote & powershellPath & quote & _
    " -NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -File " & _
    quote & watcherPath & quote

' Window style 0 keeps the console hidden. Waiting keeps this launcher inside
' the scheduled task's lifetime so Task Scheduler can stop the whole process tree.
exitCode = shell.Run(command, 0, True)
WScript.Quit exitCode
