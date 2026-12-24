# Guarda el token de la API de Hostinger y crea la tarea que mantiene la IP al dia (dns.ps1).
# Pide permiso de administrador y el token, que no se ve al pegarlo. Antes: instalar.ps1.
# Con -Fichero lo lee de ahi, borra el fichero y no pregunta nada; el resultado va a C:\web\logs\token.log.
param([switch]$Admin, [string]$Fichero)
$registro = 'C:\web\logs\token.log'
$ErrorActionPreference = 'Stop'
if (-not $Admin) {
    $argumentos = "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Admin"
    if ($Fichero) {
        Remove-Item $registro -ErrorAction SilentlyContinue
        Start-Process powershell.exe -Verb RunAs -Wait -WindowStyle Hidden -ArgumentList "$argumentos -Fichero `"$Fichero`""
        Get-Content $registro
    } else {
        Start-Process powershell.exe -Verb RunAs -ArgumentList $argumentos
    }
    exit 0
}
$resultado = try {
    $guion = 'C:\Program Files\AstroArcade\dns.ps1'
    if (-not (Test-Path $guion)) { throw 'Falta ejecutar antes instalar.ps1' }

    if ($Fichero) {
        $token = ([IO.File]::ReadAllText($Fichero)).Trim()
        Remove-Item $Fichero -Force
    } else {
        $seguro = Read-Host 'Pega el token de Hostinger y pulsa Intro' -AsSecureString
        $token = (New-Object Net.NetworkCredential('', $seguro)).Password.Trim()
    }
    if (-not $token) { throw 'No se ha pegado nada' }

    # Lo pueden leer solo administradores, SYSTEM y la cuenta de la tarea (Servicio de red, S-1-5-20)
    $carpeta = 'C:\ProgramData\AstroArcade'
    New-Item -ItemType Directory -Force $carpeta | Out-Null
    & icacls.exe $carpeta /inheritance:r /grant:r '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-18:(OI)(CI)F' '*S-1-5-20:(OI)(CI)R' | Out-Null
    if ($LASTEXITCODE) { throw 'icacls ha fallado' }
    [IO.File]::WriteAllText("$carpeta\hostinger.token", $token)

    $tarea = 'AstroArcade - actualizar IP'
    $accion = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -ExecutionPolicy Bypass -File `"$guion`""
    $cada5 = New-ScheduledTaskTrigger -Once -At (Get-Date) -RepetitionInterval (New-TimeSpan -Minutes 5)
    $quien = New-ScheduledTaskPrincipal -UserId 'S-1-5-20' -LogonType ServiceAccount
    $ajustes = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -MultipleInstances IgnoreNew -ExecutionTimeLimit (New-TimeSpan -Minutes 3)
    Register-ScheduledTask -TaskName $tarea -Action $accion -Trigger $cada5 -Principal $quien -Settings $ajustes -Force | Out-Null

    Start-ScheduledTask $tarea
    do { Start-Sleep 1 } while ((Get-ScheduledTask $tarea).State -eq 'Running')
    if ((Get-ScheduledTaskInfo $tarea).LastTaskResult -eq 0) { 'Hecho: la IP de Hostinger esta al dia.' }
    else { 'El token se ha guardado, pero la actualizacion ha fallado:'; Get-Content C:\web\logs\dns.log -Tail 1 }
} catch { "ERROR: $_" }
if ($Fichero) { $resultado | Set-Content $registro } else { $resultado; Read-Host 'Intro para cerrar' }
