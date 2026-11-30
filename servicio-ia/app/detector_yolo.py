"""
Detector real: carga los pesos entrenados (best.pt) con ultralytics y corre la inferencia.

ultralytics se importa solo aqui y solo al crear el detector, asi el modo simulado
arranca rapido y no necesita torch.
"""

from datetime import datetime
from pathlib import Path

from PIL import Image

from app.configuracion import CLASES
from app.rafaga import Cuadro, DeteccionCuadro

# Confianza minima que se le pide al modelo. Es mucho menor que el umbral a proposito:
# se quieren tambien las detecciones flojas para reportar "que tan cerca estuvo".
# El umbral de verdad se aplica despues, en la rafaga.
CONFIANZA_MINIMA = 0.05


class ErrorModelo(Exception):
    """El archivo de pesos no existe, no se pudo cargar o no tiene las clases esperadas."""


class DetectorYolo:
    def __init__(self, ruta: Path, version: str = ""):
        if not ruta.is_file():
            raise ErrorModelo(f"No existe el archivo de pesos: {ruta}")

        try:
            from ultralytics import YOLO
        except ImportError as e:
            raise ErrorModelo("Falta ultralytics. Instale las dependencias: pip install -r requirements.txt") from e

        try:
            self._modelo = YOLO(str(ruta))
        except Exception as e:  # el archivo existe pero no es un modelo valido
            raise ErrorModelo(f"No se pudo cargar el modelo {ruta.name}: {e}") from e

        self.nombres: dict[int, str] = dict(self._modelo.names)
        if set(self.nombres.values()) != set(CLASES):
            raise ErrorModelo(
                f"El modelo tiene las clases {sorted(self.nombres.values())} "
                f"y se esperaban exactamente {list(CLASES)}."
            )

        # Si no se indica version: nombre del archivo y fecha en que se guardo, p. ej. "best-2026-12-03".
        fecha = datetime.fromtimestamp(ruta.stat().st_mtime).strftime("%Y-%m-%d")
        self.version = version or f"{ruta.stem}-{fecha}"

    def detectar_cuadros(self, imagenes: list[Image.Image]) -> list[Cuadro]:
        resultados = self._modelo.predict(imagenes, conf=CONFIANZA_MINIMA, verbose=False)
        return [self._mejor_por_clase(r) for r in resultados]

    def _mejor_por_clase(self, resultado) -> Cuadro:
        """De todas las cajas de un cuadro, se queda con la de mas confianza de cada prenda."""
        cuadro: Cuadro = {}
        cajas = resultado.boxes
        for indice_clase, confianza, xyxy in zip(cajas.cls.tolist(), cajas.conf.tolist(), cajas.xyxy.tolist()):
            clase = self.nombres[int(indice_clase)]
            if clase not in cuadro or confianza > cuadro[clase].confianza:
                cuadro[clase] = DeteccionCuadro(round(float(confianza), 4), [int(round(v)) for v in xyxy])
        return cuadro
