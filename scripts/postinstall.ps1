# An upgrade closes a running AirName, so start it again for each signed-in user.
# This runs as SYSTEM; a short-lived task puts the process in the user's session.
$exe = 'C:\Program Files\AirName\airname.exe'
$users = Get-CimInstance Win32_Process -Filter "Name='explorer.exe'" -ErrorAction SilentlyContinue | ForEach-Object {
    $owner = Invoke-CimMethod -InputObject $_ -MethodName GetOwner
    if ($owner.User) { "$($owner.Domain)\$($owner.User)" }
} | Sort-Object -Unique
foreach ($user in $users) {
    $task = "AirName start $([Guid]::NewGuid().ToString('N'))"
    try {
        Register-ScheduledTask -TaskName $task -ErrorAction Stop `
            -Action (New-ScheduledTaskAction -Execute $exe) `
            -Principal (New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive) `
            -Settings (New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit ([TimeSpan]::Zero)) | Out-Null
        Start-ScheduledTask -TaskName $task -ErrorAction Stop
        Start-Sleep -Seconds 3
    } catch {
        Write-Warning "AirName did not start for ${user}: $($_.Exception.Message)"
    } finally {
        Unregister-ScheduledTask -TaskName $task -Confirm:$false -ErrorAction SilentlyContinue
    }
}
