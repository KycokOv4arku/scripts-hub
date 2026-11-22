# Registers the "Startup 1 AHK" logon task. autostart.ahk then launches every AHK script in
# its list 5 s after logon, ahead of Explorer's Startup-folder queue (items ~30 s apart).
# Other apps' logon tasks are machine-specific and registered from private config, not here.
# Safe to re-run.

$ErrorActionPreference = 'Stop'
$user = "$env:USERDOMAIN\$env:USERNAME"
# #SingleInstance compares path strings, so the task must use the same D:\yd spelling as
# ad-hoc restarts, whichever symlink this script was invoked through.
$root = $PSScriptRoot -replace '^D:\\(YandexDisk|Yandex\.Disk)(?=\\)', 'D:\yd'

# Priority 4 = normal. The Task Scheduler default (7) runs the app, and everything it
# spawns, at below-normal CPU and low I/O priority.
$settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
    -ExecutionTimeLimit ([TimeSpan]::Zero) -Priority 4 -MultipleInstances IgnoreNew
$principal = New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive -RunLevel Limited
$action = New-ScheduledTaskAction -Execute 'C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe' `
    -Argument "`"$root\autostart.ahk`"" -WorkingDirectory $root
$trigger = New-ScheduledTaskTrigger -AtLogOn -User $user
$trigger.Delay = 'PT5S'

Register-ScheduledTask -TaskName 'Startup 1 AHK' -Action $action -Trigger $trigger `
    -Principal $principal -Settings $settings -Force | Out-Null
Write-Host "registered 'Startup 1 AHK' (+PT5S) -> $root\autostart.ahk"
