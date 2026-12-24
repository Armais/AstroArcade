# Mantiene el registro A de astroarcade.es en Hostinger con la IP publica de esta conexion, que cambia.
# Lo ejecuta cada 5 minutos la tarea "AstroArcade - actualizar IP", que crea guardar-token.ps1.
# Registro: C:\web\logs\dns.log (solo cambios y errores). Los parametros son para probarlo.
param(
    [string]$Api = 'https://developers.hostinger.com',
    [string]$Token = 'C:\ProgramData\AstroArcade\hostinger.token',
    [string]$Log = 'C:\web\logs\dns.log'
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$zona = "$Api/api/dns/v1/zones/astroarcade.es"

function Write-Registro($texto) { Add-Content $Log "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $texto" }
function Get-IpPublica($url) {
    $ip = "$(Invoke-RestMethod $url -TimeoutSec 15)".Trim()
    if ($ip -notmatch '^(\d{1,3}\.){3}\d{1,3}$') { throw "$url no ha devuelto una IPv4" }
    $ip
}

try {
    $cabeceras = @{ Authorization = "Bearer $((Get-Content $Token -Raw).Trim())" }
    $ip = Get-IpPublica 'https://checkip.amazonaws.com'

    $registros = Invoke-RestMethod $zona -Headers $cabeceras -TimeoutSec 20
    $actuales = @($registros | Where-Object { $_.name -eq '@' -and $_.type -eq 'A' } | ForEach-Object { $_.records } | ForEach-Object { $_.content })
    if ($actuales.Count -eq 1 -and $actuales[0] -eq $ip) { exit 0 }
    if ($actuales.Count -gt 1) { throw "Hay varios registros A en @ ($($actuales -join ', ')): dejar solo uno en hPanel" }

    # Antes de cambiar nada, que otro servicio diga la misma IP
    $otra = Get-IpPublica 'https://api.ipify.org'
    if ($otra -ne $ip) { throw "Los dos servicios no dan la misma IP ($ip y $otra)" }

    if ($actuales.Count -eq 1) {
        $metodo = 'Patch'
        $cuerpo = @{ name = '@'; type = 'A'; content = $actuales[0]; new_content = $ip; ttl = 300 }
    } else {
        $metodo = 'Post'
        $cuerpo = @{ name = '@'; type = 'A'; content = $ip; ttl = 300 }
    }
    Invoke-RestMethod "$zona/records" -Method $metodo -Headers $cabeceras -ContentType 'application/json' -Body ($cuerpo | ConvertTo-Json) -TimeoutSec 20 | Out-Null
    Write-Registro "IP cambiada: $($actuales -join '') -> $ip"
    exit 0
} catch {
    Write-Registro "ERROR: $($_.Exception.Message)"
    exit 1
}
