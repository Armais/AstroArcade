# Publica la version web de un juego en astroarcade.es, desde cualquier PC con este repo y gh:
#
#   powershell -ExecutionPolicy Bypass -File tools\servidor\publicar-juego.ps1 orbit-rivals 1.7.0 OrbitRivals-web.zip
#
# El zip es el mismo que se sube a itch.io: index.html, index.js, index.wasm e index.data en la raiz.
# Lo sube a las releases de GitHub y apunta la version en juegos.txt. Falta el commit y el push: el
# servidor lo descarga y lo pone en 5 minutos. Una build nueva de la misma version: 1.7.0-2.
param([Parameter(Mandatory)][string]$Juego, [Parameter(Mandatory)][string]$Version, [Parameter(Mandatory)][string]$Zip)
$ErrorActionPreference = 'Stop'
$lista = "$PSScriptRoot\juegos.txt"
if ($Juego -cnotmatch '^[a-z0-9-]+$' -or $Version -notmatch '^[0-9A-Za-z][0-9A-Za-z.-]*$') { throw 'Juego en minusculas (orbit-rivals) y version sin espacios (1.7.0)' }
if (-not (Test-Path "$PSScriptRoot\..\..\$Juego\jugar")) { throw "No hay pagina $Juego/jugar/ en la web" }

Add-Type -AssemblyName System.IO.Compression.FileSystem
$z = [IO.Compression.ZipFile]::OpenRead((Resolve-Path $Zip).Path)
try { $dentro = $z.Entries.FullName } finally { $z.Dispose() }
$faltan = 'index.html', 'index.js', 'index.wasm', 'index.data' | Where-Object { $_ -notin $dentro }
if ($faltan) { throw "Al zip le falta en la raiz: $($faltan -join ', ')" }

$nombre = "$Juego-$Version"
$copia = Join-Path ([IO.Path]::GetTempPath()) "$nombre.zip"
Copy-Item $Zip $copia -Force
try {
    & gh release create $nombre $copia --repo Armais/AstroArcade --title "$Juego $Version (web)" --notes 'La version que se juega en astroarcade.es.' --latest=false
    if ($LASTEXITCODE) { throw 'gh no ha podido crear la release' }
    $linea = "$Juego $Version $((Get-FileHash $copia).Hash.ToLower())"
} finally { Remove-Item $copia }

$otras = [IO.File]::ReadAllLines($lista) | Where-Object { $_ -notmatch "^$Juego " }
[IO.File]::WriteAllText($lista, ((@($otras) + $linea) -join "`n") + "`n", (New-Object Text.UTF8Encoding $false))
"Apuntado en juegos.txt: $linea"
'Falta el commit y el push a main.'
