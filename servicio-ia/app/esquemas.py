"""Forma de las respuestas JSON del servicio."""

from pydantic import BaseModel


class Deteccion(BaseModel):
    clase: str
    detectado: bool
    confianza: float
    # [x1, y1, x2, y2] en pixeles de la imagen anotada; null si no se detecto.
    caja: list[int] | None


class RespuestaDeteccion(BaseModel):
    version_modelo: str
    umbral: float
    cuadros_evaluados: int
    detecciones: list[Deteccion]
    # JPEG en base64 con las cajas dibujadas: es la evidencia que guarda el panel.
    imagen_anotada_base64: str


class RespuestaEncuadre(BaseModel):
    listo: bool
    # "listo", "sin_persona", "una_persona", "alejese", "acerquese", "centrese" o "de_frente".
    indicacion: str


class RespuestaSalud(BaseModel):
    estado: str  # "ok" o "error"
    modo_simulado: bool
    modelo_cargado: bool
    version_modelo: str | None
    umbral: float
    encuadre_disponible: bool  # si se puede usar POST /encuadre
    error: str | None = None
