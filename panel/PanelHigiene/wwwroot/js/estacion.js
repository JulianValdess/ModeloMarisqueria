// =========================================================
// Estacion de verificacion de equipo.
//
// Flujo: numero -> buscar empleado -> camara con guia -> cuenta
// regresiva (3 s) -> rafaga (5 cuadros en 2 s) -> el PANEL manda
// los cuadros al servicio de Python, evalua y guarda -> resultado
// en pantalla completa + voz -> a los 5 s, listo para el siguiente.
//
// Aqui NO se usa htmx: la camara, la rafaga y la voz requieren JavaScript.
// =========================================================
(function () {
  "use strict";

  const CUADROS = 5;
  const DURACION_RAFAGA_MS = 2000;
  const CUENTA_REGRESIVA = 3;
  const SEGUNDOS_RESULTADO = 5;
  const SEGUNDOS_ERROR = 15;
  const ANCHO_MAXIMO = 960; // ancho maximo del cuadro que se envia (el alto es 4/3)

  const raiz = document.getElementById("estacion");
  if (!raiz) return;

  const $ = (id) => document.getElementById(id);
  const el = {
    pasoNumero: $("paso-numero"),
    pasoCamara: $("paso-camara"),
    form: $("form-numero"),
    numero: $("numero"),
    mensaje: $("mensaje-numero"),
    nombre: $("empleado-nombre"),
    area: $("empleado-area"),
    video: $("video"),
    cuenta: $("cuenta"),
    destello: $("destello"),
    estado: $("estado-camara"),
    cancelar: $("boton-cancelar"),
    resultado: $("resultado"),
    resultadoIcono: $("resultado-icono"),
    resultadoNombre: $("resultado-nombre"),
    resultadoTitulo: $("resultado-titulo"),
    resultadoDetalle: $("resultado-detalle"),
    resultadoImagen: $("resultado-imagen"),
    resultadoSegundos: $("resultado-segundos"),
    error: $("error"),
    errorDetalle: $("error-detalle"),
    reintentar: $("boton-reintentar"),
    salir: $("boton-salir"),
  };

  const lienzo = document.createElement("canvas");
  let empleado = null;     // { id, nombre, area, requisitos }
  let flujoCamara = null;  // MediaStream
  let temporizador = null; // regreso automatico al inicio
  let buscando = false;    // evita buscar dos veces con doble toque
  // Cada intento tiene un numero. Si se cancela, los pasos que sigan corriendo del
  // intento viejo ven que ya no es el actual y se detienen.
  let intento = 0;

  // ---------- Voz ----------

  let vozDesbloqueada = false;

  // El navegador solo deja hablar despues de un gesto de la persona. Esta funcion se llama
  // DENTRO del gesto (tocar Confirmar o pulsar Enter) con una frase muda, asi la primera
  // reproduccion ocurre despues de ese gesto y las siguientes ya estan permitidas.
  function desbloquearVoz() {
    if (vozDesbloqueada || !("speechSynthesis" in window)) return;
    const muda = new SpeechSynthesisUtterance(" ");
    muda.volume = 0;
    speechSynthesis.speak(muda);
    vozDesbloqueada = true;
  }

  function vozEspanol() {
    const voces = speechSynthesis.getVoices();
    return voces.find((v) => v.lang === "es-MX")
      || voces.find((v) => v.lang.toLowerCase().startsWith("es"))
      || null;
  }

  function hablar(texto) {
    if (!("speechSynthesis" in window)) return;
    speechSynthesis.cancel();
    const frase = new SpeechSynthesisUtterance(texto);
    frase.lang = "es-MX";
    const voz = vozEspanol();
    if (voz) frase.voice = voz;
    frase.rate = 0.95;
    speechSynthesis.speak(frase);
  }

  if ("speechSynthesis" in window) speechSynthesis.getVoices(); // Chrome carga la lista despues

  // ---------- Utilidades ----------

  const esperar = (ms) => new Promise((ok) => setTimeout(ok, ms));

  function unirConY(lista) {
    if (lista.length <= 1) return lista.join("");
    return lista.slice(0, -1).join(", ") + " y " + lista[lista.length - 1];
  }

  function token() {
    return raiz.querySelector('input[name="__RequestVerificationToken"]').value;
  }

  // Nombre del equipo: se fija una vez abriendo /Estacion?dispositivo=Tablet%20cocina
  // y se recuerda en este navegador. Si no, el de appsettings.json.
  function nombreDispositivo() {
    const deUrl = new URLSearchParams(location.search).get("dispositivo");
    try {
      if (deUrl) localStorage.setItem("estacion.dispositivo", deUrl.trim());
      return localStorage.getItem("estacion.dispositivo") || raiz.dataset.dispositivo;
    } catch {
      return deUrl || raiz.dataset.dispositivo;
    }
  }

  function mostrar(paso) {
    el.pasoNumero.hidden = paso !== "numero";
    el.pasoCamara.hidden = paso !== "camara";
    el.resultado.hidden = paso !== "resultado";
    el.error.hidden = paso !== "error";
    raiz.dataset.paso = paso;
  }

  function mensaje(texto) {
    el.mensaje.textContent = texto;
    el.mensaje.hidden = false;
  }

  function ocultarMensaje() {
    el.mensaje.hidden = true;
  }

  // ---------- Paso 1: numero ----------

  el.numero.addEventListener("input", () => {
    el.numero.value = el.numero.value.replace(/\D/g, "").slice(0, 10);
    ocultarMensaje();
  });

  el.form.addEventListener("click", (e) => {
    const tecla = e.target.closest("button[data-digito], button[data-accion]");
    if (!tecla) return;
    if (tecla.dataset.digito && el.numero.value.length < 10) {
      el.numero.value += tecla.dataset.digito;
    } else if (tecla.dataset.accion === "borrar") {
      el.numero.value = el.numero.value.slice(0, -1);
    }
    ocultarMensaje();
    el.numero.focus({ preventScroll: true });
  });

  el.form.addEventListener("submit", (e) => {
    e.preventDefault();
    desbloquearVoz(); // estamos dentro del gesto de la persona
    buscarEmpleado();
  });

  async function buscarEmpleado() {
    const numero = el.numero.value.trim();
    if (!numero) {
      mensaje("Escriba su número de empleado.");
      return;
    }
    if (buscando) return;
    buscando = true;

    try {
      const url = new URL(raiz.dataset.urlEmpleado, location.origin);
      url.searchParams.set("numero", numero);
      const respuesta = await fetch(url, { headers: { Accept: "application/json" } });
      const datos = await respuesta.json().catch(() => ({}));
      if (!respuesta.ok) {
        mensaje(datos.error || "No se pudo buscar el número. Intente de nuevo.");
        hablar("No encontramos ese número");
        return;
      }
      empleado = datos;
      iniciarCaptura();
    } catch {
      mensaje("No hay conexión con el panel. Intente de nuevo.");
    } finally {
      buscando = false;
    }
  }

  // ---------- Paso 2: camara, cuenta regresiva y rafaga ----------

  async function iniciarCaptura() {
    const esteIntento = ++intento;
    const vigente = () => esteIntento === intento;

    el.nombre.textContent = empleado.nombre;
    el.area.textContent = empleado.requisitos.length
      ? `${empleado.area} · su área pide ${unirConY(empleado.requisitos)}`
      : `${empleado.area} · su área no pide prendas`;
    el.estado.textContent = "Encendiendo la cámara…";
    el.cancelar.hidden = false;
    el.cuenta.hidden = true;
    mostrar("camara");

    if (!navigator.mediaDevices || !navigator.mediaDevices.getUserMedia) {
      mostrarError("La cámara solo funciona si el panel se abre en esta misma computadora (localhost) o con https.");
      return;
    }

    try {
      flujoCamara = await navigator.mediaDevices.getUserMedia({
        video: { facingMode: "user", width: { ideal: 1280 }, height: { ideal: 720 } },
        audio: false,
      });
    } catch (e) {
      if (!vigente()) return;
      mostrarError(
        e.name === "NotAllowedError" ? "El navegador no tiene permiso para usar la cámara. Permítalo desde el candado de la barra de direcciones."
          : e.name === "NotFoundError" ? "No se encontró ninguna cámara conectada."
            : "No se pudo encender la cámara. Revise que ningún otro programa la esté usando.");
      return;
    }
    if (!vigente()) {
      apagarCamara();
      return;
    }

    el.video.srcObject = flujoCamara;
    await el.video.play().catch(() => { });
    await videoListo();
    if (!vigente()) return;

    // Cuenta regresiva.
    el.estado.textContent = "Quédese quieto dentro de la silueta.";
    el.cuenta.hidden = false;
    for (let n = CUENTA_REGRESIVA; n > 0; n--) {
      if (!vigente()) return;
      el.cuenta.textContent = n;
      await esperar(1000);
    }
    el.cuenta.hidden = true;

    // Rafaga: 5 cuadros repartidos en 2 segundos.
    el.estado.textContent = "Tomando fotos… no se mueva.";
    const cuadros = [];
    const inicio = performance.now();
    for (let i = 0; i < CUADROS; i++) {
      if (!vigente()) return;
      const momento = inicio + (i * DURACION_RAFAGA_MS) / (CUADROS - 1);
      await esperar(Math.max(0, momento - performance.now()));
      cuadros.push(await tomarCuadro());
      destello();
    }
    apagarCamara();

    await verificar(cuadros, vigente);
  }

  function videoListo() {
    if (el.video.readyState >= 2 && el.video.videoWidth) return Promise.resolve();
    return new Promise((ok) => el.video.addEventListener("loadeddata", ok, { once: true }));
  }

  // Toma un cuadro con el MISMO recorte vertical (3:4) que la persona ve en pantalla,
  // asi lo que se evalua es lo que estaba dentro de la guia (y no alguien al lado).
  // No se voltea como espejo: la evidencia queda como la ve la camara.
  function tomarCuadro() {
    const ancho = el.video.videoWidth;
    const alto = el.video.videoHeight;
    let recorteAncho = ancho;
    let recorteAlto = alto;
    if (ancho / alto > 3 / 4) recorteAncho = Math.round((alto * 3) / 4);
    else recorteAlto = Math.round((ancho * 4) / 3);

    const escala = Math.min(1, ANCHO_MAXIMO / recorteAncho);
    lienzo.width = Math.round(recorteAncho * escala);
    lienzo.height = Math.round(recorteAlto * escala);
    lienzo.getContext("2d").drawImage(
      el.video,
      (ancho - recorteAncho) / 2, (alto - recorteAlto) / 2, recorteAncho, recorteAlto,
      0, 0, lienzo.width, lienzo.height);

    return new Promise((ok, falla) =>
      lienzo.toBlob((b) => (b ? ok(b) : falla(new Error("No se pudo tomar la foto"))), "image/jpeg", 0.85));
  }

  function destello() {
    el.destello.hidden = false;
    el.destello.classList.remove("camara__destello--activo");
    void el.destello.offsetWidth; // reinicia la animacion
    el.destello.classList.add("camara__destello--activo");
    setTimeout(() => { el.destello.hidden = true; }, 200);
  }

  function apagarCamara() {
    if (flujoCamara) flujoCamara.getTracks().forEach((pista) => pista.stop());
    flujoCamara = null;
    el.video.srcObject = null;
  }

  // ---------- Paso 3: verificar en el panel ----------

  async function verificar(cuadros, vigente) {
    el.estado.textContent = "Revisando su equipo…";
    el.cancelar.hidden = true; // ya se envio: esperar la respuesta

    const datos = new FormData();
    datos.append("__RequestVerificationToken", token());
    datos.append("empleadoId", empleado.id);
    datos.append("dispositivo", nombreDispositivo());
    cuadros.forEach((cuadro, i) => datos.append("cuadros", cuadro, `cuadro${i + 1}.jpg`));

    let respuesta;
    let cuerpo;
    try {
      respuesta = await fetch(raiz.dataset.urlVerificar, {
        method: "POST",
        body: datos,
        headers: { Accept: "application/json" },
      });
      cuerpo = await respuesta.json().catch(() => ({}));
    } catch {
      if (vigente()) mostrarError("No hay conexión con el panel. No se guardó ningún registro.");
      return;
    }
    if (!vigente()) return;

    if (!respuesta.ok) {
      mostrarError(cuerpo.error || "No se pudo revisar su equipo. No se guardó ningún registro.");
      return;
    }
    mostrarResultado(cuerpo);
  }

  // ---------- Resultado y error ----------

  function mostrarResultado(r) {
    el.resultado.classList.toggle("resultado--cumple", r.cumple);
    el.resultado.classList.toggle("resultado--falta", !r.cumple);
    el.resultadoIcono.setAttribute("href", "/lib/lucide/iconos.svg#" + (r.cumple ? "circle-check" : "circle-x"));
    el.resultadoNombre.textContent = r.nombre;
    el.resultadoTitulo.textContent = r.cumple ? "Puede pasar" : "Falta equipo";
    el.resultadoDetalle.textContent = r.cumple ? "Equipo completo" : `Falta: ${r.faltanTexto}`;
    el.resultadoImagen.src = r.imagen;
    mostrar("resultado");
    hablar(r.mensajeVoz);
    reiniciarEn(SEGUNDOS_RESULTADO, el.resultadoSegundos);
  }

  function mostrarError(texto) {
    apagarCamara();
    el.errorDetalle.textContent = texto;
    mostrar("error");
    hablar("No se pudo verificar. Intente de nuevo.");
    reiniciarEn(SEGUNDOS_ERROR);
  }

  function reiniciarEn(segundos, marcador) {
    clearInterval(temporizador);
    let quedan = segundos;
    if (marcador) marcador.textContent = quedan;
    temporizador = setInterval(() => {
      quedan--;
      if (marcador) marcador.textContent = Math.max(quedan, 0);
      if (quedan <= 0) reiniciar();
    }, 1000);
  }

  // Vuelve a la pantalla inicial, lista para la siguiente persona.
  function reiniciar() {
    clearInterval(temporizador);
    intento++; // detiene cualquier paso del intento anterior
    apagarCamara();
    empleado = null;
    el.numero.value = "";
    el.resultadoImagen.removeAttribute("src");
    ocultarMensaje();
    mostrar("numero");
    el.numero.focus({ preventScroll: true });
  }

  el.cancelar.addEventListener("click", reiniciar);
  el.salir.addEventListener("click", reiniciar);
  el.resultado.addEventListener("click", reiniciar); // tocar el resultado adelanta al siguiente
  el.reintentar.addEventListener("click", () => {
    clearInterval(temporizador);
    if (empleado) iniciarCaptura();
    else reiniciar();
  });
  document.addEventListener("keydown", (e) => {
    if (e.key === "Escape" && raiz.dataset.paso !== "numero") reiniciar();
  });
  window.addEventListener("pagehide", apagarCamara);

  mostrar("numero");
})();
