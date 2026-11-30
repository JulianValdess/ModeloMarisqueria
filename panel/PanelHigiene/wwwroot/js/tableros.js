// Tableros: un solo tooltip para todas las graficas. Cada marca trae su texto en
// data-tooltip (y tambien en <title> y en la tabla, asi el tooltip nunca es la unica
// forma de leer un valor). Se muestra igual con el raton que con el teclado (foco).
(function () {
  "use strict";

  const globo = document.createElement("div");
  globo.className = "globo-grafica";
  globo.setAttribute("role", "tooltip");
  globo.hidden = true;
  document.body.appendChild(globo);

  function mostrar(marca, x, y) {
    globo.textContent = marca.dataset.tooltip; // textContent: nunca HTML
    globo.hidden = false;
    const ancho = globo.offsetWidth;
    const izquierda = Math.min(Math.max(8, x - ancho / 2), window.innerWidth - ancho - 8);
    globo.style.left = `${izquierda + window.scrollX}px`;
    globo.style.top = `${y + window.scrollY - globo.offsetHeight - 12}px`;
  }

  function ocultar() {
    globo.hidden = true;
  }

  document.addEventListener("pointermove", (e) => {
    const marca = e.target.closest?.("[data-tooltip]");
    if (marca) mostrar(marca, e.clientX, e.clientY);
    else ocultar();
  });

  document.addEventListener("focusin", (e) => {
    const marca = e.target.closest?.("[data-tooltip]");
    if (!marca) return;
    const caja = marca.getBoundingClientRect();
    mostrar(marca, caja.left + caja.width / 2, caja.top);
  });

  document.addEventListener("focusout", ocultar);
  document.addEventListener("htmx:beforeSwap", ocultar);
})();
