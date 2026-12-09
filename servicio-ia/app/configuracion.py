"""Configuracion del servicio. Se lee de variables de entorno o del archivo .env."""

from pathlib import Path

from pydantic import Field, field_validator
from pydantic_settings import BaseSettings, SettingsConfigDict

# Clases del modelo: exactamente estas, en este orden (es el orden de la respuesta).
CLASES = ("gorra", "cubrebocas", "mandil")

CARPETA_SERVICIO = Path(__file__).resolve().parent.parent


class Configuracion(BaseSettings):
    model_config = SettingsConfigDict(env_file=CARPETA_SERVICIO / ".env", env_file_encoding="utf-8", extra="ignore")

    # true: no carga ningun modelo y devuelve detecciones simuladas (para desarrollar el panel).
    # false: carga RUTA_MODELO con ultralytics y corre la inferencia de verdad.
    modo_simulado: bool = True

    # Pesos entrenados (best.pt). Una ruta relativa se toma desde la carpeta servicio-ia/.
    ruta_modelo: Path = Path("modelos/best.pt")

    # Modelo de pose ya entrenado, para revisar el encuadre (POST /encuadre). Si el archivo no esta,
    # el servicio funciona igual y la Estacion toma la foto sin revisar la posicion.
    ruta_modelo_pose: Path = Path("modelos/yolov8n-pose.pt")

    # Version que se reporta al panel. Vacia = se deduce del archivo de pesos.
    version_modelo: str = ""

    # Confianza minima (0 a 1) para declarar PRESENTE una prenda en un cuadro.
    # Conviene un umbral ALTO: decir que alguien cumple cuando no trae cubrebocas es mucho
    # peor que mandarlo a reintentar. Un falso "si trae" deja pasar un riesgo sanitario;
    # un falso "no trae" solo cuesta otra foto. El panel puede mandar otro umbral por peticion.
    # 0.6 sale de modelo/tabla_umbrales.py: en validacion, de 0.55 a 0.70 no hubo errores y con 0.5
    # hubo un falso "cumple".
    umbral_confianza: float = Field(default=0.6, gt=0, lt=1)

    # Cuantas imagenes se aceptan por peticion (una rafaga).
    max_imagenes: int = Field(default=10, ge=1)

    # Solo para el modo simulado: semilla fija para repetir resultados (vacia = al azar).
    semilla_simulado: int | None = None

    @field_validator("semilla_simulado", mode="before")
    @classmethod
    def _vacia_es_ninguna(cls, valor):
        # En .env.ejemplo la linea viene como "SEMILLA_SIMULADO=" (vacia = al azar): no es un error.
        if isinstance(valor, str) and not valor.strip():
            return None
        return valor

    def ruta_modelo_absoluta(self) -> Path:
        return CARPETA_SERVICIO / self.ruta_modelo  # si ya es absoluta, queda igual

    def ruta_modelo_pose_absoluta(self) -> Path:
        return CARPETA_SERVICIO / self.ruta_modelo_pose
