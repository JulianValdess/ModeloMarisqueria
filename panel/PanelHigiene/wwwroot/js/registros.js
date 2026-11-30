// Registros: abre el <dialog> cuando htmx termina de cargar un detalle.
// Sin JavaScript nada de esto corre y el enlace lleva a la pagina del detalle.
(function () {
  "use strict";

  const dialogo = document.getElementById("detalle");
  if (!dialogo) return;

  document.body.addEventListener("htmx:afterSwap", (e) => {
    if (e.detail.target.id === "detalle-contenido" && !dialogo.open) dialogo.showModal();
  });

  // Clic fuera del contenido (en el fondo oscuro) tambien cierra.
  dialogo.addEventListener("click", (e) => {
    if (e.target === dialogo) dialogo.close();
  });

  // Al cerrar se vacia, para que al abrir otro no se vea un instante el anterior.
  dialogo.addEventListener("close", () => {
    document.getElementById("detalle-contenido").innerHTML = "";
  });
})();
