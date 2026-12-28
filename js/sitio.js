// Astro Arcade: el video de la portada, los trailers y el visor de capturas. Sin dependencias:
// sin JavaScript la portada se queda con la imagen fija, los trailers abren YouTube y las capturas se abren solas.
(function () {
  "use strict";
  var ingles = document.documentElement.lang === "en";

  // En Android, lo primero es instalarlo desde Google Play; en iPhone y iPad (que se presenta como un Mac con
  // pantalla táctil), desde el App Store si está; en el PC, jugar en el navegador
  var ua = navigator.userAgent;
  if (/Android/i.test(ua)) document.documentElement.classList.add("android");
  else if (/iPhone|iPad|iPod/i.test(ua) || (/Macintosh/.test(ua) && navigator.maxTouchPoints > 1)) document.documentElement.classList.add("ios");

  // Menu del movil: se abre y se cierra sin JavaScript (es un popover), pero al elegir una seccion de
  // esta misma pagina (#juegos...) se quedaria abierto encima: se cierra al pulsar cualquier enlace
  var menu = document.getElementById("menu");
  if (menu && menu.hidePopover) {
    menu.addEventListener("click", function (ev) {
      if (ev.target.closest("a") && menu.matches(":popover-open")) menu.hidePopover();
    });
  }

  // Video de la portada: no arranca si se han pedido menos animaciones o ahorro de datos
  // (se queda la imagen fija) y se para mientras no se ve
  var fondo = document.querySelector(".portada-video video");
  var quieto = window.matchMedia && window.matchMedia("(prefers-reduced-motion: reduce)").matches;
  var ahorro = navigator.connection && navigator.connection.saveData;
  if (fondo && !quieto && !ahorro) {
    var reproducir = function () {
      var p = fondo.play();
      if (p && p.catch) p.catch(function () {});
    };
    if ("IntersectionObserver" in window) {
      new IntersectionObserver(function (cambios) {
        if (cambios[0].isIntersecting) reproducir(); else fondo.pause();
      }).observe(fondo);
    } else {
      reproducir();
    }
  }

  // Trailers: hasta que se pulsa no se pide nada a YouTube (ni su reproductor ni sus cookies)
  document.querySelectorAll("[data-youtube]").forEach(function (caja) {
    var enlace = caja.querySelector("a");
    if (!enlace) return;
    enlace.addEventListener("click", function (ev) {
      ev.preventDefault();
      var video = document.createElement("iframe");
      video.src = "https://www.youtube-nocookie.com/embed/" + caja.getAttribute("data-youtube") +
        "?autoplay=1&rel=0&hl=" + (ingles ? "en" : "es");
      video.title = enlace.getAttribute("aria-label") || "Trailer";
      video.allow = "autoplay; encrypted-media; picture-in-picture; fullscreen";
      caja.replaceChildren(video);
      video.focus();
    });
  });

  // Visor de capturas: la grande encima de la pagina; se cierra con Esc, con la X o tocando fuera.
  // Se pasa a la anterior o a la siguiente con sus botones, con las flechas del teclado o deslizando
  // el dedo; al llegar a la ultima vuelve a la primera.
  var capturas = Array.prototype.slice.call(document.querySelectorAll(".galeria a"));
  if (capturas.length && window.HTMLDialogElement) {
    var visor = document.createElement("dialog");
    visor.className = "visor";
    var grande = document.createElement("img");
    var cerrar = document.createElement("button");
    cerrar.type = "button";
    cerrar.className = "visor-cerrar";
    cerrar.textContent = "×";
    cerrar.setAttribute("aria-label", ingles ? "Close" : "Cerrar");
    var actual = 0;

    var mostrar = function (i) {
      actual = (i + capturas.length) % capturas.length;
      grande.src = capturas[actual].href;
      grande.alt = capturas[actual].querySelector("img").alt;
    };

    var paso = function (clase, texto, trazo, salto) {
      var boton = document.createElement("button");
      boton.type = "button";
      boton.className = "visor-paso " + clase;
      boton.setAttribute("aria-label", texto);
      boton.innerHTML = '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="' + trazo + '"/></svg>';
      boton.addEventListener("click", function (ev) {
        ev.stopPropagation(); // que no cierre el visor
        mostrar(actual + salto);
      });
      return boton;
    };

    visor.append(grande, cerrar);
    if (capturas.length > 1) {
      visor.append(
        paso("visor-anterior", ingles ? "Previous screenshot" : "Captura anterior", "M15 5l-7 7 7 7", -1),
        paso("visor-siguiente", ingles ? "Next screenshot" : "Captura siguiente", "M9 5l7 7-7 7", 1)
      );
    }
    document.body.appendChild(visor);

    // Deslizar: si el dedo se mueve mas en horizontal que en vertical y al menos 40 px, cambia de
    // captura y el toque no cuenta como "tocar para cerrar"
    var x0 = 0, y0 = 0, deslizado = false;
    visor.addEventListener("touchstart", function (ev) {
      x0 = ev.touches[0].clientX;
      y0 = ev.touches[0].clientY;
      deslizado = false;
    }, { passive: true });
    visor.addEventListener("touchend", function (ev) {
      var dx = ev.changedTouches[0].clientX - x0;
      var dy = ev.changedTouches[0].clientY - y0;
      if (capturas.length > 1 && Math.abs(dx) > 40 && Math.abs(dx) > Math.abs(dy)) {
        deslizado = true;
        mostrar(actual + (dx < 0 ? 1 : -1));
      }
    });

    visor.addEventListener("keydown", function (ev) {
      if (ev.key === "ArrowLeft") { ev.preventDefault(); mostrar(actual - 1); }
      if (ev.key === "ArrowRight") { ev.preventDefault(); mostrar(actual + 1); }
    });
    visor.addEventListener("click", function () {
      if (deslizado) { deslizado = false; return; }
      visor.close();
    });
    visor.addEventListener("close", function () { grande.removeAttribute("src"); });

    capturas.forEach(function (enlace, i) {
      enlace.addEventListener("click", function (ev) {
        ev.preventDefault();
        mostrar(i);
        visor.showModal();
      });
    });
  }
})();
