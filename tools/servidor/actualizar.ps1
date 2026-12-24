# Trae main a C:\web\astroarcade y las versiones nuevas de los juegos a C:\web\juegos.
# Lo ejecuta cada 5 minutos la tarea "AstroArcade - actualizar web".
# instalar.ps1 lo copia a C:\web. Registro: C:\web\logs\actualizar.log (solo cambios y errores).
$repo = 'C:\web\astroarcade'
$log = 'C:\web\logs\actualizar.log'
$git = 'C:\Program Files\Git\cmd\git.exe'
$env:GIT_TERMINAL_PROMPT = '0'

$antes = & $git -C $repo rev-parse --short HEAD
$ErrorActionPreference = 'Continue'
$salida = & $git -C $repo pull --ff-only --quiet origin main 2>&1 | ForEach-Object { "$_" }
$codigo = $LASTEXITCODE
$despues = & $git -C $repo rev-parse --short HEAD

$fecha = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
if ($codigo -ne 0) {
    Add-Content $log "$fecha ERROR $codigo en ${antes}: $($salida -join ' ')"
} elseif ($antes -ne $despues) {
    Add-Content $log "$fecha publicado $antes -> $despues"
}

$juegos = & "$PSScriptRoot\juegos.ps1" 2>&1 | ForEach-Object { "$_" }
if ($LASTEXITCODE) { $codigo = $LASTEXITCODE }
$juegos | ForEach-Object { Add-Content $log "$fecha $_" }
exit $codigo
