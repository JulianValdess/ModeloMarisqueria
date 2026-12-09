"""
Servicio de deteccion de equipo de higiene.

  POST /detectar  una o varias imagenes (rafaga) -> que prendas trae y la imagen anotada
  POST /encuadre  una imagen -> si la persona esta bien colocada para la foto
  GET  /salud     modo de operacion y version del modelo cargado

Arranque:  uvicorn app.main:app --port 8000   (desde la carpeta servicio-ia/)
"""

import logging
from contextlib import asynccontextmanager
from typing import Annotated

from fastapi import FastAPI, File, Form, HTTPException, UploadFile
from fastapi.middleware.cors import CORSMiddleware

from app import rafaga
from app.configuracion import CLASES, Configuracion
from app.detector_simulado import DetectorSimulado
from app.detector_yolo import DetectorYolo, ErrorModelo
from app.encuadre import EncuadreSimulado, EvaluadorEncuadre
from app.esquemas import Deteccion, RespuestaDeteccion, RespuestaEncuadre, RespuestaSalud
from app.imagenes import ImagenInvalida, a_base64_jpeg, anotar, leer_imagen

log = logging.getLogger("servicio-ia")


def crear_detector(config: Configuracion):
    """Elige el detector segun MODO_SIMULADO."""
    if config.modo_simulado:
        return DetectorSimulado(config.semilla_simulado)
    return DetectorYolo(config.ruta_modelo_absoluta(), config.version_modelo)


def crear_app(config: Configuracion | None = None) -> FastAPI:
    config = config or Configuracion()

    @asynccontextmanager
    async def ciclo_de_vida(app: FastAPI):
        # El modelo se carga una sola vez al arrancar. Si falla, el servicio sigue arriba
        # para que /salud explique el problema, y /detectar responde 503.
        app.state.detector = None
        app.state.error_modelo = None
        try:
            app.state.detector = crear_detector(config)
            modo = "SIMULADO" if config.modo_simulado else "REAL"
            log.info("Modo %s, modelo %s", modo, app.state.detector.version)
        except ErrorModelo as e:
            app.state.error_modelo = str(e)
            log.error("No se cargo el modelo: %s", e)

        # El encuadre es una ayuda: si no carga, /detectar sigue funcionando.
        app.state.encuadre = None
        try:
            app.state.encuadre = (EncuadreSimulado() if config.modo_simulado
                                  else EvaluadorEncuadre(config.ruta_modelo_pose_absoluta()))
        except Exception as e:
            log.warning("Sin revision de encuadre: %s", e)
        yield

    app = FastAPI(title="Servicio IA - Equipo de higiene", lifespan=ciclo_de_vida)

    # El panel corre en localhost (cualquier puerto) y llama a este servicio.
    app.add_middleware(
        CORSMiddleware,
        allow_origin_regex=r"^https?://(localhost|127\.0\.0\.1)(:\d+)?$",
        allow_methods=["GET", "POST"],
        allow_headers=["*"],
    )

    @app.get("/salud", response_model=RespuestaSalud)
    def salud() -> RespuestaSalud:
        detector = app.state.detector
        return RespuestaSalud(
            estado="ok" if detector else "error",
            modo_simulado=config.modo_simulado,
            modelo_cargado=detector is not None,
            version_modelo=detector.version if detector else None,
            umbral=config.umbral_confianza,
            encuadre_disponible=app.state.encuadre is not None,
            error=app.state.error_modelo,
        )

    @app.post("/detectar", response_model=RespuestaDeteccion)
    async def detectar(
        imagenes: Annotated[list[UploadFile], File(description="Uno o varios cuadros de la camara")],
        umbral: Annotated[float | None, Form(gt=0, lt=1, description="Opcional; por defecto el de la configuracion")] = None,
        obligatorias: Annotated[list[str] | None, Form(
            description="Opcional: prendas que exige el area (se repite el campo). Solo cambian la franja "
                        "de la imagen anotada. Sin el campo = las tres; un solo valor vacio = ninguna.")] = None,
    ) -> RespuestaDeteccion:
        detector = app.state.detector
        if detector is None:
            raise HTTPException(503, f"El modelo no esta disponible: {app.state.error_modelo}")
        if len(imagenes) > config.max_imagenes:
            raise HTTPException(400, f"Se aceptan hasta {config.max_imagenes} imagenes por peticion.")
        if obligatorias is not None:
            obligatorias = [o.strip() for o in obligatorias if o.strip()]
            desconocidas = [o for o in obligatorias if o not in CLASES]
            if desconocidas:
                raise HTTPException(400, f"Prendas desconocidas en 'obligatorias': {desconocidas}. "
                                         f"Validas: {list(CLASES)}.")

        try:
            cuadros_img = [leer_imagen(await f.read(), f.filename or "sin nombre") for f in imagenes]
        except ImagenInvalida as e:
            raise HTTPException(400, str(e)) from e

        umbral_usado = umbral if umbral is not None else config.umbral_confianza
        cuadros = detector.detectar_cuadros(cuadros_img)
        resultado = rafaga.combinar(cuadros, umbral_usado)

        anotada = anotar(cuadros_img[resultado.indice_mejor_cuadro], resultado.prendas, obligatorias)
        return RespuestaDeteccion(
            version_modelo=detector.version,
            umbral=umbral_usado,
            cuadros_evaluados=len(cuadros_img),
            detecciones=[Deteccion(clase=p.clase, detectado=p.detectado, confianza=p.confianza, caja=p.caja)
                         for p in resultado.prendas],
            imagen_anotada_base64=a_base64_jpeg(anotada),
        )

    # Sin async: asi FastAPI la corre en otro hilo y no detiene las demas peticiones.
    @app.post("/encuadre", response_model=RespuestaEncuadre)
    def encuadre(imagen: Annotated[UploadFile, File(description="Un cuadro de la camara")]) -> RespuestaEncuadre:
        if app.state.encuadre is None:
            raise HTTPException(503, "La revision de encuadre no esta disponible.")
        try:
            cuadro = leer_imagen(imagen.file.read(), imagen.filename or "sin nombre")
        except ImagenInvalida as e:
            raise HTTPException(400, str(e)) from e
        indicacion = app.state.encuadre.revisar(cuadro)
        return RespuestaEncuadre(listo=indicacion == "listo", indicacion=indicacion)

    return app


logging.basicConfig(level=logging.INFO, format="%(levelname)s %(name)s: %(message)s")
app = crear_app()
