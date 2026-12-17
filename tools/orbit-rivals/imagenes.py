"""Las imagenes de Orbit Rivals en la web, sacadas del juego (el repo OrbitRivals, al lado de este).

    python tools/orbit-rivals/imagenes.py capturas   # img/capturas/orbit-rivals/<es|en>-<1..6>-<1280|640>.webp
    python tools/orbit-rivals/imagenes.py prensa     # descargas/orbit-rivals-prensa.zip (portada, cabecera y 16 capturas)
    python tools/orbit-rivals/imagenes.py video      # video/portada-orbit-rivals.mp4 e img/portada-orbit-rivals.webp

Antes, en OrbitRivals: el ejecutable compilado, las capturas de la ficha en es-ES y en-US (tools/store/make_store_shots.py
--pc: salen de build/store/ficha/<idioma>/pc/crudas, sin rotulo) y store/feature_graphic.png al dia. `prensa` y `video`
abren el juego, con la ventana fuera de la pantalla y sin sonido. Necesita Pillow y ffmpeg.

Despues, a mano: el ?v= de lo que cambie (AGENTS.md, «Cache»), los textos alternativos de orbit-rivals/ y
en/orbit-rivals/ si cambia lo que se ve, y el tamano del zip en prensa/ y en/press/.
"""
import io
import os
import subprocess
import sys
import tempfile
import zipfile

from PIL import Image

WEB = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
JUEGO = os.path.join(os.path.dirname(WEB), "OrbitRivals")
IDIOMAS = {"es": "es-ES", "en": "en-US"}
GALERIA = ["tablero", "minijuegos", "ronda", "bailes", "personaje", "historia"]
PRENSA = [("tablero", "tablero", "board"), ("caminos", "caminos", "paths"), ("minijuegos", "hipercarrera", "hyperrace"),
          ("amigos", "colapso", "collapse"), ("ronda", "prisma", "prism"), ("bailes", "emotes", "emotes"),
          ("personaje", "crea_tu_personaje", "create_your_character"), ("historia", "orbit_station", "orbit_station")]
# El video: minijuego, semilla, segundos de juego antes de grabar y primer fotograma que se usa (4 s cada uno)
TOMAS = [("hipercarrera", 80, 4.0, 15), ("colapso", 78, 5.0, 15), ("prisma", 79, 5.0, 28)]


def cruda(lang, clave):
    return Image.open(os.path.join(JUEGO, "build", "store", "ficha", IDIOMAS[lang], "pc", "crudas",
                                   f"ficha_{clave}.png")).convert("RGB")


def capturas():
    for lang in IDIOMAS:
        for n, clave in enumerate(GALERIA, 1):
            im = cruda(lang, clave)
            for w, calidad in ((1280, 82), (640, 80)):
                im.resize((w, w * 9 // 16), Image.LANCZOS).save(
                    os.path.join(WEB, "img", "capturas", "orbit-rivals", f"{lang}-{n}-{w}.webp"), quality=calidad, method=6)


def prensa():
    sys.path.insert(0, os.path.join(JUEGO, "tools", "store"))
    import make_store_art as arte
    with tempfile.TemporaryDirectory() as tmp:
        arte.capture(tmp)
        fondo = Image.open(os.path.join(tmp, arte.FONDO + ".png")).convert("RGB")
    logo = Image.open(os.path.join(JUEGO, "assets", "textures", "logo.png")).convert("RGBA")
    ruta = os.path.join(WEB, "descargas", "orbit-rivals-prensa.zip")
    with zipfile.ZipFile(ruta, "w", zipfile.ZIP_DEFLATED) as z:
        b = io.BytesIO()
        arte.compose(fondo, logo, (1260, 1000), arte.cast()).save(b, "PNG", optimize=True)
        z.writestr("orbit-rivals-portada.png", b.getvalue())
        z.write(os.path.join(JUEGO, "store", "feature_graphic.png"), "orbit-rivals-cabecera.png")
        for k, lang in enumerate(IDIOMAS, 1):
            for n, toma in enumerate(PRENSA, 1):
                b = io.BytesIO()
                cruda(lang, toma[0]).save(b, "JPEG", quality=92, subsampling=0, optimize=True)
                z.writestr(f"capturas-{lang}/{n:02d}_{toma[k]}.jpg", b.getvalue())
    print(f"{ruta}: {os.path.getsize(ruta) / 1e6:.1f} MB")


def video():
    """Doce segundos en bucle: tres minijuegos de bots con Fonx, Bongo, Zuri y Tusko, sin la interfaz (`ui 0`)."""
    sys.path.insert(0, os.path.join(JUEGO, "tools", "store"))
    from ventana import esconder_ventana
    with tempfile.TemporaryDirectory() as tmp:            # unos 600 MB de PNG mientras dura
        guion = ("quality 2\nwait 1.0\npress a\nwait 1.0\nscreen lobby\nwait 0.3\npick 0 9\nbot 1 3 1\nbot 2 2 1\n"
                 "bot 3 11 1\nlobby_poderes 0\n")
        for mini, semilla, desde, primero in TOMAS:
            guion += (f"speed 4\nui 1\npractice {mini} {semilla}\nwait 2.0\npress a\nuntil phase mini_play 30\n"
                      f"botify 0\nwait {desde}\nspeed 1\nui 0\n")
            guion += "".join(f"shot {mini}_{i:03d}\n" for i in range(primero + 120))
        with open(os.path.join(tmp, "guion.txt"), "w", newline="\n") as f:
            f.write(guion + "quit\n")
        env = dict(os.environ, ORBIT_NOVSYNC="1", SDL_AUDIO_DRIVER="dummy", ORBIT_SIN_CUENTA="1",
                   ORBIT_SAVE_DIR=os.path.join(tmp, "save"))
        p = subprocess.Popen([os.path.join(JUEGO, "OrbitRivals"), "--lang", "es", "--window", "1920x1080", "--script",
                              os.path.join(tmp, "guion.txt"), "--shots", tmp], cwd=JUEGO, env=env,
                             stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        esconder_ventana(p)
        if p.wait():
            raise SystemExit("el juego ha fallado al grabar")
        mp4 = os.path.join(WEB, "video", "portada-orbit-rivals.mp4")
        entradas = []
        for mini, _, _, primero in TOMAS:
            entradas += ["-framerate", "30", "-start_number", str(primero), "-t", "4", "-i", os.path.join(tmp, mini + "_%03d.png")]
        subprocess.run(["ffmpeg", "-v", "error", "-y", *entradas, "-filter_complex",
                        "[0:v][1:v][2:v]concat=n=3:v=1:a=0,scale=1280:720:flags=lanczos,format=yuv420p[v]", "-map", "[v]",
                        "-an", "-c:v", "libx264", "-preset", "veryslow", "-crf", "28", "-profile:v", "high",
                        "-movflags", "+faststart", mp4], check=True)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", mp4, "-frames:v", "1", "-update", "1", "-c:v", "libwebp",
                    "-quality", "75", os.path.join(WEB, "img", "portada-orbit-rivals.webp")], check=True)


if __name__ == "__main__":
    ordenes = {"capturas": capturas, "prensa": prensa, "video": video}
    if len(sys.argv) < 2 or any(a not in ordenes for a in sys.argv[1:]):
        raise SystemExit(__doc__)
    for a in sys.argv[1:]:
        ordenes[a]()
