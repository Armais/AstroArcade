# Servir la web y los juegos desde un PC con Windows

El PC sirve astroarcade.es y los servidores de los juegos directamente a internet, sin Cloudflare ni otro
intermediario.

```
visitante → DNS de Hostinger (IP de casa) → router (puertos 80 y 443) → Caddy → C:\web\astroarcade (la web)
                                                                              → C:\web\juegos (los juegos del navegador)
                                                                              → 127.0.0.1:<puerto> (el servidor de cada juego)
```

**Estado (24-12-2026):** el dominio ya apunta a este PC. Queda quitar Cloudflare (paso 5), no antes del
26-12-2026.

El repo es público: no escribir aquí la IP de casa, contraseñas ni tokens.

## Desplegar un cambio

1. Hacer el cambio en el repo de trabajo, nunca en `C:\web\astroarcade`.
2. Commit y push a `main`.
3. En 5 minutos como mucho está publicado. Para no esperar:

   ```powershell
   Start-ScheduledTask 'AstroArcade - actualizar web'
   ```
4. Comprobar qué commit se está sirviendo:

   ```powershell
   git -C C:\web\astroarcade log -1 --oneline
   ```

**Deshacer un despliegue:** `git revert <commit>` y push. No usar push forzado: la tarea solo avanza
(`--ff-only`) y se quedaría parada.

**Cambios que piden algo más que un push:**

| Si cambia… | Hay que… |
|---|---|
| `Caddyfile`, `actualizar.ps1`, `juegos.ps1` o `dns.ps1` | Ejecutar otra vez `instalar.ps1`: valida el `Caddyfile` y recarga Caddy sin cortes. Solo lo reinicia si cambia la versión de Caddy |
| El fichero o la rotación de `log`, en `Caddyfile` | Además, `Restart-Service caddy` como administrador: al recargar sigue con la rotación de antes |
| `_headers` (solo lo lee Pages) | Hacer el mismo cambio en `Caddyfile` y ejecutar `instalar.ps1` |
| Un fichero nuevo del repo que no deba publicarse | Añadirlo a `@privado` en `Caddyfile` y a la lista `sparse-checkout` de `instalar.ps1`; después, `git -C C:\web\astroarcade sparse-checkout add '!/ruta'` |

## Juegos del navegador

Las páginas «Jugar» cargan el juego de `https://astroarcade.es/juegos/<juego>/`, sin itch.io. Las builds pesan
demasiado para el repo: el zip de cada versión va en las
[releases de GitHub](https://github.com/Armais/AstroArcade/releases) y `juegos.txt` dice cuál se sirve.

**Publicar una versión**, desde cualquier PC con este repo y `gh`, con el mismo zip que se sube a itch.io:

```powershell
powershell -ExecutionPolicy Bypass -File tools\servidor\publicar-juego.ps1 orbit-rivals 1.7.0 OrbitRivals-web.zip
git commit -am "Orbit Rivals 1.7.0 en el navegador"; git push
```

En 5 minutos, más lo que tarde en bajar el zip, el servidor la pone; hasta entonces se sigue jugando a la
anterior. `actualizar.log` lo apunta. Una build nueva de la misma versión se llama `1.7.0-2`. **Deshacerla:**
`git revert` de ese commit y push.

**Añadir un juego:** su página `<juego>/jugar/` y `en/<juego>/play/`, copiadas de las de otro, y publicarlo igual.

Lo que hay que saber:

- **Lo guardado en el navegador depende de la dirección.** No cambiar `/juegos/<juego>/`, el dominio ni el
  nombre que `juegos.ps1` le pone a la base de datos: los jugadores perderían su partida.
- **Entrar con Google en Orbit Rivals** pide que `https://astroarcade.es/juegos/orbit-rivals/login.html` esté en
  Supabase → Authentication → URL Configuration → Redirect URLs.
- **La subida de casa es el límite.** Orbit Rivals son 114 MB comprimido y Cotton vs Ants 145 MB, solo la primera
  vez y con cada versión. El 24-12-2026, con el PC por Wi-Fi de 2,4 GHz, la subida era de 19 Mbps: casi un minuto
  para un jugador solo, y se reparte entre los que descarguen a la vez y las partidas en línea. Mejor por cable.

## Servidores de los juegos

Cada juego tiene su subdominio, y Caddy pasa sus conexiones a un puerto que solo existe dentro del PC. El
certificado lo saca solo.

| Juego | Dirección | Puerto | Carpeta |
|---|---|---|---|
| Duel Rivals | `wss://duel.astroarcade.es` | 7744 | `proyectos\servidor\DuelRivals` |

**Añadir otro:**

1. Su servidor, en `proyectos\servidor\<Juego>`, con un puerto que no use nadie y escuchando solo en
   `127.0.0.1`. Cómo se arranca y se mantiene es cosa del repo de ese juego.
2. En `Caddyfile`, una línea debajo de la de Duel Rivals: `import juego <subdominio> <puerto>`.
3. Ejecutar `instalar.ps1`. Caddy se recarga sin cortar la web ni las partidas de los demás juegos.
4. Comprobar `https://<subdominio>.astroarcade.es` con los datos del móvil y apuntarlo en la tabla de arriba.

No se toca el router ni Hostinger: el registro comodín `*` manda aquí cualquier subdominio. Lo que hay que
saber del servidor de un juego:

- Tiene que hablar `https` o WebSocket (`wss://` por fuera, sin cifrar por dentro). Uno que use UDP no pasa
  por Caddy y necesita su propio puerto en el router y en el cortafuegos.
- La IP del jugador le llega en `X-Forwarded-For`. `CF-Connecting-IP` se quita, porque sin Cloudflare la
  podría inventar cualquiera.
- El subdominio va dentro del juego publicado: cambiarlo después deja sin conexión a las versiones viejas.

## Verla desde casa

El router no deja abrir `https://astroarcade.es` desde la propia red. En cualquier aparato de casa se entra
con la IP local del PC: `http://<IP local>`, que sale con `ipconfig`. Es la misma web, sin candado, y con
`http://` delante. En el propio PC también vale <http://localhost:8080>.

Por la IP sale la web con los juegos del navegador, pero no los servidores de los juegos.

## Qué hay instalado

| Pieza | Dónde |
|---|---|
| Copia publicada (solo se lee) | `C:\web\astroarcade`; sus datos de git, en `C:\web\astroarcade.git` |
| Juegos del navegador | `C:\web\juegos\<juego>`: la versión puesta y la anterior. Los pone `C:\web\juegos.ps1` |
| Caddy y su configuración | `C:\Program Files\Caddy`; servicio `caddy`, con la cuenta LocalService |
| Control de Caddy (para recargarlo) | `C:\ProgramData\AstroArcade-caddy`, que solo abren un administrador y Caddy |
| Certificados HTTPS | Los pide y renueva Caddy solo. Necesita los puertos 80 y 443 abiertos |
| Publicar los cambios de `main` y los juegos | Tarea `AstroArcade - actualizar web`, cada 5 minutos: `C:\web\actualizar.ps1` |
| Mantener la IP en Hostinger | Tarea `AstroArcade - actualizar IP`, cada 5 minutos: `C:\Program Files\AstroArcade\dns.ps1` |
| Token de Hostinger | `C:\ProgramData\AstroArcade\hostinger.token`, que solo lee un administrador y la tarea |
| Cortafuegos | Dos reglas `AstroArcade web`, solo para Caddy |
| Registros | `C:\web\logs`: `caddy.log` (uno por día, 14 días, con las IP recortadas: lo promete la privacidad de los juegos), `actualizar.log`, `dns.log`, `instalar.log`. No se guardan las visitas |

Todo arranca con Windows, sin iniciar sesión.

## Instalarlo en un PC

Hace falta Git en `C:\Program Files\Git`. Desde la raíz del repo, en PowerShell normal:

```powershell
winget install CaddyServer.Caddy
powershell -ExecutionPolicy Bypass -File tools\servidor\instalar.ps1
```

Windows pide permiso de administrador una vez. Al acabar tiene que decir `Web local: 200`, y la web se
ve en <http://localhost:8080>. El PC no debe suspenderse: `powercfg /change standby-timeout-ac 0`.

## Pasar el dominio al PC

Mientras los nameservers no se propagan, los visitantes siguen viendo Pages: la web no se corta.

### 1. Router

En <http://192.168.1.1>:

1. **Reservar la IP del PC** (DHCP, reserva o IP fija), para que siempre sea la misma. La IP y la MAC se
   ven con `ipconfig /all`. Si el PC pasa de Wi-Fi a cable cambian las dos, y hay que rehacer este
   apartado.
2. **Abrir puertos** (NAT, reenvío de puertos) hacia esa IP: TCP 80 → 80, TCP 443 → 443 y, opcional,
   UDP 443 → 443 (HTTP/3). Ninguno más. Si el router dice que están ocupados, suele ser su
   administración remota: desactivarla.
3. **Probar** desde un móvil con el Wi-Fi apagado: `http://<IP pública>` tiene que decir «el puerto 80
   llega a este PC». La IP pública sale con `curl.exe -4 https://checkip.amazonaws.com`. Sin móvil,
   desde el PC: `curl.exe -4 https://ifconfig.co/port/80` y `/port/443` tienen que dar `"reachable": true`.

La operadora tiene que dar una IP pública propia (sin CGNAT): la IP de internet que enseña el router
tiene que ser la misma que da esa orden.

### 2. Nameservers y registros en Hostinger

En hPanel → Dominios → `astroarcade.es` → DNS/Nameservers. El panel no deja tocar los registros hasta que
los nameservers son los suyos, así que van seguidos:

1. Cambiar nameservers → «Utilice los servidores de nombres Hostinger» → Guardar.
2. Enseguida, dejar así los registros de `@`, `www` y `*`, y borrar cualquier otro A, AAAA o ALIAS de ellos
   (Hostinger pone los de su alojamiento):

   | Tipo | Nombre | Valor | TTL |
   |---|---|---|---|
   | A | `@` | la IP pública | 300 |
   | CNAME | `www` | `astroarcade.es` | 300 |
   | CNAME | `*` | `astroarcade.es` | 300 |
   | TXT | `@` | `google-site-verification=…`, el que ya está | 14400 |

El cambio tarda entre minutos y 24 horas. Lo que dice el registro `.es`, sin esperar a las cachés:

```powershell
nslookup -norecurse -type=NS astroarcade.es ns1.nic.es
```

Cuando salgan los de Hostinger (`dns-parking.com`), Caddy consigue los certificados solo, porque lo
reintenta cada cierto tiempo. Para que sea en el momento: `Restart-Service caddy`, como administrador.

### 3. Token para mantener la IP

La IP de casa cambia de vez en cuando, y sin esto la web se cae cuando cambia. En hPanel → API → Tokens
API → Nuevo token, crear uno que nunca caduque (el actual se llama «AstroArcade IP del PC»). Después,
ejecutar lo siguiente, que lo pide y deja en marcha la tarea. El token da acceso a toda la cuenta de
Hostinger: no va al repo ni a ningún chat. Si se filtra, se borra en esa misma página y se crea otro.

```powershell
powershell -ExecutionPolicy Bypass -File tools\servidor\guardar-token.ps1
```

### 4. Comprobar

`https://astroarcade.es` carga con el candado, `https://www.astroarcade.es` lleva a la anterior, y

```powershell
curl.exe -sI https://astroarcade.es | Select-String '^(server|via)'    # Caddy, no cloudflare
```

Mejor con los datos del móvil: ver «Va desde fuera y no desde casa», más abajo.

### 5. Quitar Cloudflare

A los dos días, si todo va bien: borrar el proyecto `astroarcade` de Workers & Pages y el sitio
`astroarcade.es` de la cuenta. Hasta entonces se puede volver atrás poniendo otra vez en hPanel los
nameservers de Cloudflare.

## Si algo va mal

```powershell
Get-Service caddy                                               # Running
Invoke-WebRequest http://127.0.0.1:8080 -UseBasicParsing        # 200: Caddy funciona
Get-ScheduledTask 'AstroArcade*' | Get-ScheduledTaskInfo        # LastTaskResult 0 en las dos
Get-Content C:\web\logs\actualizar.log, C:\web\logs\dns.log -Tail 20
Get-Content C:\web\logs\caddy.log -Tail 20
```

- **La web local no va:** `Restart-Service caddy`, como administrador, y mirar `caddy.log`.
- **La local va y el dominio no:** comparar `nslookup astroarcade.es 8.8.8.8` con
  `curl.exe -4 https://checkip.amazonaws.com`. Si no coinciden, es la IP: mirar `dns.log`. Si coinciden,
  es el router: los puertos o la IP reservada.
- **Va desde fuera y no desde casa:** es lo normal, el router no deja entrar por la IP pública desde dentro.
  Mirar «Verla desde casa».
- **Un juego del navegador no carga:** tiene que existir `C:\web\juegos\<juego>\index.html`. Si no, el motivo está
  en `actualizar.log`.
- **La web va y el servidor de un juego no:** `curl.exe http://127.0.0.1:<puerto>` en el PC. Si no contesta, es el servidor
  de ese juego.
- **Aviso de certificado:** Caddy no ha podido pedirlo. Tienen que llegar los puertos 80 y 443; el motivo
  está en `caddy.log`.
- **`dns.log` da 401:** el token ha caducado o se ha borrado. Crear otro y repetir `guardar-token.ps1`.
- **No llegan los cambios:** mirar `actualizar.log`. Si alguien tocó `C:\web\astroarcade`, `git status`
  allí dice qué; esa carpeta no debe tener cambios propios.

Si el PC, la luz o la conexión fallan, se caen la web y todos los juegos: no hay copia de reserva en otro sitio.

## Quitarlo todo

Primero, llevar el dominio a otro alojamiento, cerrar los puertos en el router y borrar el token en
hPanel. Después, en PowerShell como administrador:

```powershell
Stop-Service caddy; sc.exe delete caddy
Get-ScheduledTask 'AstroArcade*' | Unregister-ScheduledTask -Confirm:$false
Remove-NetFirewallRule -Group AstroArcade
Remove-Item -Recurse -Force 'C:\Program Files\Caddy', 'C:\Program Files\AstroArcade', C:\ProgramData\AstroArcade, C:\ProgramData\AstroArcade-caddy, C:\web
```
