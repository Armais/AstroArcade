# Deja este PC sirviendo la web y los juegos en los puertos 80 y 443. Se repite para aplicar un cambio:
# si Caddy ya esta en marcha, lo recarga sin cortar la web ni las partidas.
# Se ejecuta sin ser administrador: pide permiso (UAC) solo para el servicio, el cortafuegos y la tarea.
# Antes: winget install CaddyServer.Caddy
param([switch]$Admin, [string]$Usuario, [string]$CaddyExe)
$ErrorActionPreference = 'Stop'

$web = 'C:\web'
$repo = "$web\astroarcade"
$gitdir = "$web\astroarcade.git"
$logs = "$web\logs"
$destino = 'C:\Program Files\Caddy'
$git = 'C:\Program Files\Git\cmd\git.exe'
$control = 'C:\ProgramData\AstroArcade-caddy'
$tarea = 'AstroArcade - actualizar web'

if (-not $Admin) {
    New-Item -ItemType Directory -Force $logs | Out-Null
    if (-not (Test-Path $repo)) {
        # Los datos de git van fuera de la carpeta publicada y lo privado ni se descarga
        & $git clone --no-checkout --branch main "--separate-git-dir=$gitdir" -c core.autocrlf=false https://github.com/Armais/AstroArcade.git $repo
        if ($LASTEXITCODE) { throw 'Ha fallado el clon' }
        '/*', '!/tools/', '!/AGENTS.md', '!/CLAUDE.md', '!/.htaccess', '!/_headers' |
            & $git -C $repo sparse-checkout set --no-cone --stdin
        & $git -C $repo checkout main
        if ($LASTEXITCODE) { throw 'Ha fallado el checkout' }
    }
    Copy-Item "$PSScriptRoot\actualizar.ps1", "$PSScriptRoot\juegos.ps1" $web -Force
    New-Item -ItemType Directory -Force "$web\juegos" | Out-Null

    $CaddyExe = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\CaddyServer.Caddy*\caddy.exe" |
        Select-Object -First 1 -ExpandProperty FullName
    if (-not $CaddyExe) { throw 'Falta Caddy: winget install CaddyServer.Caddy' }

    # Un Caddyfile malo no llega a instalarse
    $ErrorActionPreference = 'Continue'
    $salida = & $CaddyExe validate --config "$PSScriptRoot\Caddyfile" --adapter caddyfile 2>&1 | ForEach-Object { "$_" }
    $ErrorActionPreference = 'Stop'
    if ($LASTEXITCODE) { throw "El Caddyfile no vale: $($salida[-1])" }

    $yo = [Security.Principal.WindowsIdentity]::GetCurrent().Name
    $argumentos = "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Admin -Usuario `"$yo`" -CaddyExe `"$CaddyExe`""
    $p = Start-Process powershell.exe -Verb RunAs -Wait -PassThru -WindowStyle Hidden -ArgumentList $argumentos
    Get-Content "$logs\instalar.log"
    if ($p.ExitCode) { throw "La parte de administrador ha fallado ($($p.ExitCode))" }

    $r = Invoke-WebRequest http://127.0.0.1:8080/ -UseBasicParsing -TimeoutSec 10
    "Web local: $($r.StatusCode)"
    exit 0
}

# --- Desde aqui, como administrador ---
try {
    $hecho = @()
    $servicio = Get-Service caddy -ErrorAction SilentlyContinue
    New-Item -ItemType Directory -Force $destino, $control | Out-Null

    # Quien entra en la carpeta de control puede cambiar la configuracion: administradores, SYSTEM y Caddy
    & icacls.exe $control /inheritance:r /grant:r '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-18:(OI)(CI)F' '*S-1-5-19:(OI)(CI)M' | Out-Null
    if ($LASTEXITCODE) { throw 'icacls ha fallado' }

    $mismoCaddy = (Test-Path "$destino\caddy.exe") -and (Get-FileHash "$destino\caddy.exe").Hash -eq (Get-FileHash $CaddyExe).Hash
    if ($servicio -and -not $mismoCaddy) { Stop-Service caddy; $servicio.WaitForStatus('Stopped', '00:00:30') }
    if (-not $mismoCaddy) { Copy-Item $CaddyExe "$destino\caddy.exe" -Force }
    Copy-Item "$PSScriptRoot\Caddyfile" "$destino\Caddyfile" -Force

    # dns.ps1 corre con una cuenta de servicio: va donde solo escribe un administrador
    New-Item -ItemType Directory -Force 'C:\Program Files\AstroArcade' | Out-Null
    Copy-Item "$PSScriptRoot\dns.ps1" 'C:\Program Files\AstroArcade' -Force

    # Caddy corre como LocalService (S-1-5-19) y dns.ps1 como Servicio de red (S-1-5-20)
    & icacls.exe $logs /grant '*S-1-5-19:(OI)(CI)M' '*S-1-5-20:(OI)(CI)M' | Out-Null
    if ($LASTEXITCODE) { throw 'icacls ha fallado' }

    if (-not $servicio) {
        $binario = "`"$destino\caddy.exe`" run --config `"$destino\Caddyfile`" --adapter caddyfile"
        New-Service -Name caddy -DisplayName 'Caddy (web Astro Arcade)' -BinaryPathName $binario -StartupType Automatic | Out-Null
        $c = Get-CimInstance Win32_Service -Filter "Name='caddy'"
        $r = Invoke-CimMethod $c -MethodName Change -Arguments @{ StartName = 'NT AUTHORITY\LocalService'; StartPassword = '' }
        if ($r.ReturnValue) { throw "No se pudo poner LocalService ($($r.ReturnValue))" }
        & sc.exe failure caddy reset= 86400 actions= restart/5000/restart/5000/restart/60000 | Out-Null
    }
    $recargado = $false
    if ((Get-Service caddy).Status -eq 'Running') {
        $ErrorActionPreference = 'Continue'
        foreach ($intento in 1..3) {
            & "$destino\caddy.exe" reload --config "$destino\Caddyfile" --adapter caddyfile --address "unix/$($control -replace '\\', '/')/admin.sock" 2>&1 | Out-Null
            if ($LASTEXITCODE -eq 0) { $recargado = $true; break }
            Start-Sleep 2
        }
        $ErrorActionPreference = 'Stop'
        if (-not $recargado) { Restart-Service caddy }
    } else {
        Start-Service caddy
    }
    $hecho += if ($recargado) { 'Caddy recargado sin cortes' } else { 'Caddy arrancado de nuevo' }

    # Solo entra lo que va a Caddy por 80 y 443 (el 443 UDP es HTTP/3)
    if (-not (Get-NetFirewallRule -Group 'AstroArcade' -ErrorAction SilentlyContinue)) {
        New-NetFirewallRule -DisplayName 'AstroArcade web (TCP)' -Group 'AstroArcade' -Direction Inbound -Action Allow -Program "$destino\caddy.exe" -Protocol TCP -LocalPort 80, 443 | Out-Null
        New-NetFirewallRule -DisplayName 'AstroArcade web (UDP)' -Group 'AstroArcade' -Direction Inbound -Action Allow -Program "$destino\caddy.exe" -Protocol UDP -LocalPort 443 | Out-Null
    }
    $hecho += 'Cortafuegos abierto para Caddy'

    # S4U: funciona sin sesion iniciada y sin guardar la contrasena
    $accion = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -ExecutionPolicy Bypass -File $web\actualizar.ps1"
    $cada5 = New-ScheduledTaskTrigger -Once -At (Get-Date) -RepetitionInterval (New-TimeSpan -Minutes 5)
    $quien = New-ScheduledTaskPrincipal -UserId $Usuario -LogonType S4U -RunLevel Limited
    $ajustes = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -MultipleInstances IgnoreNew -ExecutionTimeLimit (New-TimeSpan -Minutes 10)
    Register-ScheduledTask -TaskName $tarea -Action $accion -Trigger $cada5 -Principal $quien -Settings $ajustes -Force | Out-Null
    $hecho += "Tarea '$tarea' registrada"
    $hecho | Set-Content "$logs\instalar.log"
    exit 0
} catch {
    @($hecho) + "ERROR: $_" | Set-Content "$logs\instalar.log"
    exit 1
}
