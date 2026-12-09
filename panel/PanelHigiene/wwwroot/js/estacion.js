// =========================================================
// Estacion de verificacion de equipo.
//
// Flujo: numero -> buscar empleado -> camara con guia -> esperar a
// que la persona este dentro de la silueta -> cuenta regresiva (3 s) -> rafaga (5 cuadros en 2 s) -> el PANEL manda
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

  // Encuadre: se manda un cuadro chico y el servicio dice si la persona esta bien colocada.
  const ANCHO_ENCUADRE = 360;
  const PAUSA_ENCUADRE_MS = 250;
  const LISTOS_SEGUIDOS = 3;          // para no disparar si solo va pasando
  const FALLAS_ENCUADRE = 3;          // si el servicio no contesta, se sigue sin revisar la posicion
  const SEGUNDOS_ENCUADRE = 60;       // sin lograrlo: se apaga la camara y se avisa
  const PAUSA_VOZ_ENCUADRE_MS = 5000; // para no repetir la indicacion sin parar
  const INDICACION_INICIAL = "Colóquese dentro de la silueta, de la cadera para arriba";
  const INDICACIONES = {
    listo: "Muy bien, quédese quieto",
    sin_persona: "Colóquese frente a la cámara",
    una_persona: "Solo una persona frente a la cámara",
    alejese: "Aléjese: debe verse de la cabeza a la cadera",
    acerquese: "Acérquese un poco",
    centrese: "Muévase al centro de la silueta",
    de_frente: "Póngase de frente a la cámara",
  };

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
    camara: $("camara"),
    indicacion: $("indicacion"),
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
    el.indicacion.textContent = INDICACION_INICIAL;
    el.camara.classList.remove("camara--lista");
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

    // Espera a que este bien colocada y cuenta. Si se mueve durante la cuenta, vuelve a empezar.
    const limite = performance.now() + SEGUNDOS_ENCUADRE * 1000;
    let revisar = raiz.dataset.exigirEncuadre === "si";
    do {
      if (revisar) {
        const resultado = await esperarEncuadre(vigente, limite);
        if (!vigente()) return;
        if (resultado === "tiempo") {
          mostrarError("No logramos ubicarle dentro de la silueta. No se guardó ningún registro.");
          return;
        }
        if (resultado === "sin-servicio") revisar = false;
      }
    } while (!(await contar(vigente, revisar)) && vigente());
    if (!vigente()) return;

    // Rafaga: 5 cuadros repartidos en 2 segundos.
    el.estado.textContent = "Tomando fotos… no se mueva.";
    const cuadros = [];
    const inicio = performance.now();
    for (let i = 0; i < CUADROS; i++) {
      if (!vigente()) return;
      const momento = inicio + (i * DURACION_RAFAGA_MS) / (CUADROS - 1);
      await esperar(Math.max(0, momento - performance.now()));
      cuadros.push(await tomarCuadro(ANCHO_MAXIMO));
      destello();
    }
    apagarCamara();

    await verificar(cuadros, vigente);
  }

  // Pregunta al panel si la persona esta bien colocada. Devuelve la indicacion, o null si no se pudo.
  async function pedirEncuadre() {
    try {
      const datos = new FormData();
      datos.append("__RequestVerificationToken", token());
      datos.append("cuadro", await tomarCuadro(ANCHO_ENCUADRE), "cuadro.jpg");
      const respuesta = await fetch(raiz.dataset.urlEncuadre, { method: "POST", body: datos });
      return respuesta.ok ? (await respuesta.json()).indicacion : null;
    } catch {
      return null;
    }
  }

  function mostrarIndicacion(indicacion) {
    const texto = INDICACIONES[indicacion] || INDICACION_INICIAL;
    if (el.indicacion.textContent !== texto) el.indicacion.textContent = texto;
    if (el.estado.textContent !== texto) el.estado.textContent = texto;
    el.camara.classList.toggle("camara--lista", indicacion === "listo");
  }

  // Espera varios "listo" seguidos. Devuelve "listo", "tiempo", "sin-servicio" o "cancelado".
  async function esperarEncuadre(vigente, limite) {
    let listos = 0;
    let fallas = 0;
    let anterior = null;
    let ultimaVoz = performance.now() - PAUSA_VOZ_ENCUADRE_MS / 2; // un momento para acomodarse solo
    while (vigente()) {
      if (performance.now() > limite) return "tiempo";
      const indicacion = await pedirEncuadre();
      if (!vigente()) break;

      if (indicacion === null) {
        listos = 0;
        if (++fallas >= FALLAS_ENCUADRE) {
          mostrarIndicacion(null); // como antes de tener esta revision: solo la silueta
          return "sin-servicio";
        }
      } else {
        fallas = 0;
        mostrarIndicacion(indicacion);
        listos = indicacion === "listo" ? listos + 1 : 0;
        if (listos >= LISTOS_SEGUIDOS) return "listo";
        // Se dice en voz alta solo si se repite y sin encimarse con la anterior.
        if (indicacion !== "listo" && indicacion === anterior
            && performance.now() - ultimaVoz > PAUSA_VOZ_ENCUADRE_MS) {
          hablar(INDICACIONES[indicacion] || INDICACION_INICIAL);
          ultimaVoz = performance.now();
        }
        anterior = indicacion;
      }
      await esperar(PAUSA_ENCUADRE_MS);
    }
    return "cancelado";
  }

  // Cuenta regresiva. Devuelve false si la persona se salio de la silueta (o se cancelo).
  async function contar(vigente, revisar) {
    if (!vigente()) return false;
    el.estado.textContent = "Quédese quieto dentro de la silueta.";
    el.cuenta.hidden = false;
    let completa = true;
    for (let n = CUENTA_REGRESIVA; n > 0 && completa; n--) {
      el.cuenta.textContent = n;
      const [indicacion] = await Promise.all([revisar ? pedirEncuadre() : null, esperar(1000)]);
      if (!vigente()) return false;
      if (indicacion !== null && indicacion !== "listo") {
        // Se confirma con otro cuadro: uno suelto puede salir movido.
        const otra = await pedirEncuadre();
        if (!vigente()) return false;
        if (otra !== null && otra !== "listo") {
          mostrarIndicacion(otra);
          completa = false;
        }
      }
    }
    el.cuenta.hidden = true;
    return completa;
  }

  function videoListo() {
    if (el.video.readyState >= 2 && el.video.videoWidth) return Promise.resolve();
    return new Promise((ok) => el.video.addEventListener("loadeddata", ok, { once: true }));
  }

  // Toma un cuadro con el MISMO recorte vertical (3:4) que la persona ve en pantalla,
  // asi lo que se evalua es lo que estaba dentro de la guia (y no alguien al lado).
  // No se voltea como espejo: la evidencia queda como la ve la camara.
  function tomarCuadro(anchoMaximo) {
    const ancho = el.video.videoWidth;
    const alto = el.video.videoHeight;
    let recorteAncho = ancho;
    let recorteAlto = alto;
    if (ancho / alto > 3 / 4) recorteAncho = Math.round((alto * 3) / 4);
    else recorteAlto = Math.round((ancho * 4) / 3);

    const escala = Math.min(1, anchoMaximo / recorteAncho);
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
