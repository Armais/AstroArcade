# Web de Astro Arcade — instrucciones para agentes

La web del estudio (astroarcade.es): HTML y CSS escritos a mano, sin compilar.
En español, con su copia en inglés en `en/`: todo cambio de texto va a las dos.

La sirve Cloudflare Pages (proyecto `astroarcade` en la cuenta championastroarcade@gmail.com), que
publica cada push a `main`. Su comando de build, `rm -rf AGENTS.md CLAUDE.md tools .htaccess`, saca
del despliegue lo que es del repo y no de la web. El dominio sigue registrado en Hostinger, con los
DNS en Cloudflare. La redirección de www a astroarcade.es es una regla de la zona en Cloudflare
(Rules → Redirect Rules), no está en el repo.

## El servidor: la web y los juegos en un PC

Desde el 24-12-2026 astroarcade.es lo sirve un PC con Windows: Caddy, sin Cloudflare, con los DNS en
Hostinger. Publica cada push a `main` en 5 minutos. También lleva a los servidores de los juegos, uno por
subdominio (`duel.astroarcade.es`). Cómo se despliega, se añade un juego, se instala y qué falta por hacer:
`tools/servidor/README.md`. Un cambio en `_headers` se repite en `tools/servidor/Caddyfile`.

Los juegos del navegador también los sirve ese PC, no itch.io. Cada versión web nueva se publica con
`tools/servidor/publicar-juego.ps1` (`tools/servidor/README.md`, «Juegos del navegador»), además de en itch.io.

Lo que dice arriba de Cloudflare Pages es la copia de reserva, sin los juegos del navegador, hasta que se quite.

## Novedades: una entrada por cada versión publicada de un juego

Cada versión que sale a los jugadores (Google Play, itch.io o la web) lleva su entrada, igual que sus
notas en Google Play e itch.io. Lo piden también el `AGENTS.md` o `CLAUDE.md` raíz de cada juego.

1. Un JSON en `tools/novedades/entradas/<juego>-<versión>.json`, en español e inglés. El formato está
   en la cabecera de `tools/novedades/generar.py`. `juego` es una clave de `JUEGOS` en ese script: un
   juego nuevo se añade allí primero (nombre, páginas, Google Play, App Store y prueba cerrada).
2. Los cambios cuentan lo que nota el jugador desde la entrada anterior de ese juego, sacado de los
   commits de `main` del juego, sin jerga interna (`NET_VERSION`, dethash, migraciones, pruebas…). Si
   salen varias versiones sin entrada, va una sola con la última que lo recoge todo. Una build que no
   cambia nada para el jugador no lleva entrada.
3. Los nombres de minijuegos, botones y opciones son los del juego en cada idioma (en sus catálogos,
   p. ej. `src/core/idiomas/en.cpp` en Orbit Rivals y Pinball Master, `assets/text/en.json` en Cotton
   vs Ants). En los cambios solo vale `**negrita**`.
4. `python3 tools/novedades/generar.py` rehace la lista (`novedades/`, `en/news/`), la página de cada
   entrada, las tres últimas de las portadas y el sitemap. `--comprobar` sale con 1 si falta generar.
5. Mirar las páginas en el navegador (escritorio y móvil) y hacer commit del JSON con lo generado.

- `"prueba_cerrada": true` añade la invitación a la prueba cerrada de Google Play (el grupo de testers y
  el enlace `prueba` del juego en `JUEGOS`). Cuando el juego salga para todos, se quita, y su enlace
  de la tienda va en `google_play`.
- Lo generado no se edita a mano: las carpetas `novedades/` y `en/news/` y lo que hay entre
  `<!-- novedades:inicio -->` y `<!-- novedades:fin -->` en `index.html` y `en/index.html`. Se cambia el
  JSON o el script y se regenera.

## Caché

Al cambiar `css/site.css` o un `js/*.js`, se sube su `?v=` en todas las páginas (lo explica
`_headers`). El generador copia esas versiones de `index.html`, así que después se regenera.

Las imágenes, vídeos y capturas que cambian sin cambiar de nombre, igual: el `?v=` en todas las páginas que
los enseñan (y, si es la tarjeta de un juego, `TARJETA_V` en `tools/novedades/generar.py`).

## Imágenes de Orbit Rivals

El vídeo de la portada, las capturas de su página y el kit de prensa salen del juego con
`python tools/orbit-rivals/imagenes.py capturas prensa video` (qué necesita y qué queda a mano, en su docstring).
Se rehacen cuando cambia a la vista lo que enseñan, como los cadetes nuevos de la 1.6.0.
