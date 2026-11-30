"""
Detector simulado: no carga ningun modelo. Inventa detecciones al azar pero coherentes,
para poder desarrollar el panel mientras el modelo se entrena.

Coherentes quiere decir:
- En cada peticion se decide una sola vez que prendas "trae" la persona, y los cuadros de la
  rafaga coinciden casi siempre (con algun parpadeo ocasional, como pasaria con la camara).
- Las cajas caen donde estaria cada prenda: gorra arriba, cubrebocas a media cara, mandil abajo.
"""

import random

from PIL import Image

from app.rafaga import Cuadro, DeteccionCuadro

VERSION_SIMULADA = "simulado-0.1"

PROBABILIDAD_TRAE_PRENDA = 0.75  # que tan seguido la persona trae cada prenda
PROBABILIDAD_PARPADEO = 0.15  # que tan seguido un cuadro suelto no coincide

# Zona plausible de cada prenda, como fraccion del ancho y alto: (x1, y1, x2, y2).
ZONAS = {
    "gorra": (0.32, 0.02, 0.68, 0.22),
    "cubrebocas": (0.40, 0.25, 0.60, 0.40),
    "mandil": (0.25, 0.45, 0.75, 0.97),
}


class DetectorSimulado:
    version = VERSION_SIMULADA

    def __init__(self, semilla: int | None = None):
        self._azar = random.Random(semilla)

    def detectar_cuadros(self, imagenes: list[Image.Image]) -> list[Cuadro]:
        trae = {clase: self._azar.random() < PROBABILIDAD_TRAE_PRENDA for clase in ZONAS}
        return [self._simular_cuadro(img, trae) for img in imagenes]

    def _simular_cuadro(self, imagen: Image.Image, trae: dict[str, bool]) -> Cuadro:
        cuadro: Cuadro = {}
        for clase, la_trae in trae.items():
            visible = la_trae != (self._azar.random() < PROBABILIDAD_PARPADEO)
            if visible:
                confianza = self._azar.uniform(0.60, 0.97)
            else:
                confianza = self._azar.uniform(0.02, 0.40)
            # Como un modelo real, a veces ni siquiera propone una caja para lo que no ve.
            if not visible and self._azar.random() < 0.5:
                continue
            cuadro[clase] = DeteccionCuadro(round(confianza, 4), self._caja_plausible(imagen, clase))
        return cuadro

    def _caja_plausible(self, imagen: Image.Image, clase: str) -> list[int]:
        ancho, alto = imagen.size
        x1, y1, x2, y2 = ZONAS[clase]
        mover = lambda: self._azar.uniform(-0.03, 0.03)  # noqa: E731 (un poco de movimiento)
        caja = [(x1 + mover()) * ancho, (y1 + mover()) * alto, (x2 + mover()) * ancho, (y2 + mover()) * alto]
        return [
            int(max(0, min(ancho - 1, caja[0]))),
            int(max(0, min(alto - 1, caja[1]))),
            int(max(0, min(ancho - 1, caja[2]))),
            int(max(0, min(alto - 1, caja[3]))),
        ]
