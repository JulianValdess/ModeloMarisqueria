"""
Encuadre: dice si la persona esta bien colocada dentro de la silueta ANTES de tomar las fotos.

Usa yolov8n-pose, un modelo ya entrenado por ultralytics que ubica puntos del cuerpo (nariz,
hombros, cadera). No detecta prendas ni tiene que ver con best.pt, y no reconoce a nadie.
"""

from dataclasses import dataclass
from pathlib import Path
from threading import Lock

from PIL import Image

# Posicion de cada punto en la salida del modelo (orden COCO).
NARIZ, HOMBRO_IZQ, HOMBRO_DER, CADERA_IZQ, CADERA_DER = 0, 5, 6, 11, 12

# Limites, medidos con fotos de la Estacion y de la app (2026-12-07). Las posiciones van de 0 a 1.
CONFIANZA_PERSONA = 0.5
CONFIANZA_PUNTO = 0.5
CONFIANZA_CADERA = 0.3  # fuera del cuadro sale ~0.00; a la vista, 0.96; justo en el borde, ~0.4
NARIZ_MAS_ARRIBA = 0.10  # mas arriba, la gorra se sale del cuadro
TORSO_MINIMO = 0.30  # de los hombros a la cadera; menos = la persona esta lejos
DESCENTRADO_MAXIMO = 0.12
ANCHO_DE_FRENTE = 0.45  # ancho de hombros / alto del torso; menos = esta de lado
OTRA_PERSONA = 0.6  # alguien de al menos 60 % del alto de la primera persona tambien cuenta


@dataclass
class Persona:
    alto: float  # de su caja, de 0 a 1
    puntos: list[tuple[float, float, float]]  # (x, y, confianza) de cada punto, x/y de 0 a 1


def evaluar(personas: list[Persona], proporcion: float) -> str:
    """
    Devuelve "listo" o que debe corregir la persona. `proporcion` = ancho / alto de la imagen
    (hace falta para comparar una medida horizontal con una vertical).
    """
    if not personas:
        return "sin_persona"
    personas = sorted(personas, key=lambda p: p.alto, reverse=True)
    # El detector de prendas mira todo el cuadro: la gorra de otra persona contaria como propia.
    if len(personas) > 1 and personas[1].alto >= OTRA_PERSONA * personas[0].alto:
        return "una_persona"

    puntos = personas[0].puntos
    nariz, h1, h2 = puntos[NARIZ], puntos[HOMBRO_IZQ], puntos[HOMBRO_DER]
    c1, c2 = puntos[CADERA_IZQ], puntos[CADERA_DER]

    if min(h1[2], h2[2]) < CONFIANZA_PUNTO or nariz[2] < CONFIANZA_PUNTO:
        return "de_frente"
    if nariz[1] < NARIZ_MAS_ARRIBA or (c1[2] + c2[2]) / 2 < CONFIANZA_CADERA:
        return "alejese"

    torso = (c1[1] + c2[1]) / 2 - (h1[1] + h2[1]) / 2
    if torso < TORSO_MINIMO:
        return "acerquese"
    if abs((h1[0] + h2[0]) / 2 - 0.5) > DESCENTRADO_MAXIMO:
        return "centrese"
    if abs(h1[0] - h2[0]) * proporcion / torso < ANCHO_DE_FRENTE:
        return "de_frente"
    return "listo"


class EvaluadorEncuadre:
    def __init__(self, ruta: Path):
        if not ruta.is_file():
            raise FileNotFoundError(f"No existe el modelo de pose: {ruta}")
        from ultralytics import YOLO

        self._modelo = YOLO(str(ruta))
        if self._modelo.task != "pose":
            raise ValueError(f"{ruta.name} no es un modelo de pose.")
        self._candado = Lock()  # un modelo de ultralytics no atiende dos imagenes a la vez
        # La primera imagen tarda varios segundos (ultralytics prepara el modelo). Se hace aqui, al
        # arrancar, para que no le toque a la primera persona que use la Estacion.
        self.revisar(Image.new("RGB", (360, 480), "gray"))

    def revisar(self, imagen: Image.Image) -> str:
        with self._candado:
            r = self._modelo.predict(imagen, conf=CONFIANZA_PERSONA, verbose=False)[0]
        personas = []
        if len(r.boxes):
            for caja, xy, conf in zip(r.boxes.xyxyn.tolist(), r.keypoints.xyn.tolist(), r.keypoints.conf.tolist()):
                personas.append(Persona(caja[3] - caja[1], [(x, y, c) for (x, y), c in zip(xy, conf)]))
        return evaluar(personas, imagen.width / imagen.height)


class EncuadreSimulado:
    """Modo simulado: siempre esta bien colocada, para probar el panel sin modelos."""

    def revisar(self, imagen: Image.Image) -> str:
        return "listo"
