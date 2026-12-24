# Pone en C:\web\juegos la version de cada juego que dice juegos.txt. Lo llama actualizar.ps1 cada
# 5 minutos; si no hay nada nuevo, no hace nada. instalar.ps1 lo copia a C:\web.
#
#   C:\web\juegos\<juego>\index.html     la direccion fija del juego: carga lo de la version puesta
#   C:\web\juegos\<juego>\<version>\     index.js, .wasm y .data, que no cambian nunca (y su .gz)
#
# Con cada version en su carpeta, quien esta descargando la anterior la termina sin mezclar ficheros.
# -Zips <carpeta>: usa los <juego>-<version>.zip de ahi en vez de descargarlos (para probar).
param([string]$Lista, [string]$Destino = 'C:\web\juegos', [string]$Temporal = 'C:\web\tmp', [string]$Zips)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$utf8 = New-Object Text.UTF8Encoding $false

if ($Lista) { $lineas = Get-Content $Lista }
else {
    $lineas = & 'C:\Program Files\Git\cmd\git.exe' -C C:\web\astroarcade show HEAD:tools/servidor/juegos.txt
    if ($LASTEXITCODE) { 'ERROR no se pudo leer juegos.txt'; exit 1 }
}

function Compress-Gzip([string]$ruta) {
    $entra = [IO.File]::OpenRead($ruta)
    $sale = [IO.File]::Create("$ruta.gz")
    $gz = New-Object IO.Compression.GZipStream $sale, ([IO.Compression.CompressionLevel]::Optimal)
    try { $entra.CopyTo($gz, 1MB) } finally { $gz.Dispose(); $sale.Dispose(); $entra.Dispose() }
}

# Lo que se anade a la pagina de cada juego, en vez de <script async src=index.js>
$propio = @'
<script>
/* astroarcade.es: tools/servidor/juegos.ps1 */
(function () {
  var juego = "JUEGO", version = "VERSION", datos = version + "/index.data";
  Module.locateFile = function (f) { return version + "/" + f; };

  /* Los juegos comparten origen y todos guardan en /save: sin un nombre propio, Orbit Rivals y Pinball
     Master se pisarian perfil.txt. Cambiar este nombre deja a los jugadores sin su partida guardada */
  try {
    var abre = indexedDB.open;
    indexedDB.open = function (n, v) { return abre.call(indexedDB, juego + n, v); };
  } catch (e) {}

  /* Al salir del navegador o cambiar de pestana, el juego se para solo (no hay fotogramas) pero la musica
     seguia: se para tambien, y al volver sigue donde estaba. SDL llama a resume() por su cuenta mientras
     carga: con la pagina oculta se deja para la vuelta */
  var sonidos = [];
  ["AudioContext", "webkitAudioContext"].forEach(function (nombre) {
    var Original = window[nombre];
    if (!Original) return;
    window[nombre] = class extends Original {
      constructor(o) {
        super(o);
        sonidos.push(this);
        this.addEventListener("statechange", ajusta);
      }
      resume() {
        if (!document.hidden) return super.resume();
        this.alVolver = true;
        return Promise.resolve();
      }
    };
  });
  function ajusta() {
    sonidos.forEach(function (s) {
      if (document.hidden && s.state === "running") {
        s.alVolver = true;
        s.suspend().catch(function () {});
      } else if (!document.hidden && (s.alVolver || s.state === "interrupted")) {
        s.alVolver = false;
        s.resume().catch(function () {});
      }
    });
  }
  document.addEventListener("visibilitychange", ajusta);

  /* Chrome no guarda en su cache ficheros tan grandes y los bajaria en cada visita: se guarda aqui */
  var pide = window.fetch, prefijo = "juego-" + juego + "-";
  window.fetch = async function (u, o) {
    if (u !== datos) return pide.call(window, u, o);
    var r, almacen;
    try {
      for (var c of await caches.keys())
        if (c.startsWith(prefijo) && c !== prefijo + version) await caches.delete(c);
      almacen = await caches.open(prefijo + version);
      r = await almacen.match(u);
    } catch (e) {}
    if (!r) {
      r = await pide.call(window, u, o);
      if (r.ok && almacen) almacen.put(u, r.clone()).catch(function () {});
    }
    /* Sin Content-Length, que es el comprimido, la barra de carga cuenta con el tamano de verdad */
    return new Response(r.body, { status: r.status });
  };
})();
</script><script async src="VERSION/index.js"></script>
'@

function Install-Juego([string]$juego, [string]$version, [string]$sha) {
    $carpeta = "$Destino\$juego"
    if (-not (Test-Path "$carpeta\$version")) {
        $zip = "$Temporal\$juego-$version.zip"
        $nueva = "$Temporal\$juego-$version"
        if (Test-Path $nueva) { Remove-Item -Recurse -Force $nueva }
        New-Item -ItemType Directory -Force $Temporal, $carpeta | Out-Null
        if ($Zips) { Copy-Item "$Zips\$juego-$version.zip" $zip -Force }
        else {
            & curl.exe -fsSL --retry 3 -o $zip "https://github.com/Armais/AstroArcade/releases/download/$juego-$version/$juego-$version.zip"
            if ($LASTEXITCODE) { throw "no se pudo descargar ($LASTEXITCODE)" }
        }
        if ((Get-FileHash $zip).Hash -ne $sha) { throw 'el SHA-256 del zip no es el de juegos.txt' }
        Expand-Archive $zip $nueva
        foreach ($f in 'index.js', 'index.wasm', 'index.data') { Compress-Gzip "$nueva\$f" }
        Move-Item $nueva "$carpeta\$version"
        Remove-Item $zip
    }

    $html = [IO.File]::ReadAllText("$carpeta\$version\index.html")
    $carga = [regex]::Matches($html, '<script async src="?index\.js"?></script>')
    if ($carga.Count -ne 1) { throw 'index.html no carga index.js como se esperaba' }
    $html = $html.Replace($carga[0].Value, $propio.Replace('JUEGO', $juego).Replace('VERSION', $version))
    $pagina = "$carpeta\index.html"
    if ((Test-Path $pagina) -and [IO.File]::ReadAllText($pagina) -ceq $html) { return }

    # Lo demas (login.html, iconos) va junto a index.html, donde lo buscan el juego y Google
    Get-ChildItem "$carpeta\$version" -File | Where-Object { $_.Name -notmatch '^index\.' } |
        Copy-Item -Destination $carpeta -Force
    [IO.File]::WriteAllText($pagina, $html, $utf8)
    "$juego $version"

    # Se queda la anterior, por si alguien la esta descargando
    Get-ChildItem $carpeta -Directory | Where-Object Name -ne $version | Sort-Object LastWriteTime -Descending |
        Select-Object -Skip 1 | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
}

$fallos = 0
foreach ($l in $lineas) {
    if ($l -notmatch '^([a-z0-9-]+) +([0-9A-Za-z][0-9A-Za-z.-]*) +([0-9a-fA-F]{64})\s*$') {
        if ($l -and -not $l.StartsWith('#')) { "ERROR linea de juegos.txt: $l"; $fallos++ }
        continue
    }
    $juego, $version, $sha = $Matches[1..3]
    try { Install-Juego $juego $version $sha } catch { "ERROR $juego ${version}: $_"; $fallos++ }
}
exit $fallos
