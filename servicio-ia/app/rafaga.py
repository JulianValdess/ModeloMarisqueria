"""
Logica de rafaga: junta los resultados de varios cuadros en una sola decision por prenda.

Cada detector (simulado o YOLO) entrega, por cada cuadro, la mejor caja de cada prenda que
vio (aunque su confianza sea baja). Aqui se aplica el umbral y se vota por mayoria, lo que
protege contra parpadeos y desenfoque de movimiento en un cuadro suelto.
"""

from dataclasses import dataclass

from app.configuracion import CLASES


@dataclass
class DeteccionCuadro:
    """La mejor deteccion de una prenda en un cuadro."""

    confianza: float
    caja: list[int]  # [x1, y1, x2, y2]


# Un cuadro: para cada prenda que el modelo vio, su mejor deteccion.
Cuadro = dict[str, DeteccionCuadro]


@dataclass
class ResultadoPrenda:
    clase: str
    detectado: bool
    confianza: float
    caja: list[int] | None


@dataclass
class ResultadoRafaga:
    prendas: list[ResultadoPrenda]  # en el orden de CLASES
    indice_mejor_cuadro: int  # el cuadro que se usa como imagen anotada


def combinar(cuadros: list[Cuadro], umbral: float) -> ResultadoRafaga:
    """
    Decide cada prenda por mayoria:
    - En un cuadro, la prenda cuenta como vista si su confianza es >= umbral.
    - Queda DETECTADA si se vio en MAS de la mitad de los cuadros (2 de 3, 3 de 4...).
    - Confianza reportada: si quedo detectada, el promedio de los cuadros donde se vio;
      si no, el promedio de su mejor confianza en todos los cuadros (0 si nunca aparecio),
      para que el panel sepa si estuvo cerca.
    - Caja reportada: la del cuadro elegido para la imagen anotada; si ahi no se vio, la del
      cuadro donde tuvo mas confianza. Las prendas no detectadas no llevan caja.
    """
    if not cuadros:
        raise ValueError("Se necesita al menos un cuadro.")

    total = len(cuadros)
    vistas: dict[str, list[int]] = {}  # prenda -> indices de cuadros donde se vio
    detectadas: list[str] = []
    for clase in CLASES:
        vistas[clase] = [i for i, c in enumerate(cuadros) if clase in c and c[clase].confianza >= umbral]
        if len(vistas[clase]) > total / 2:
            detectadas.append(clase)

    mejor = _elegir_mejor_cuadro(cuadros, detectadas, umbral)

    prendas = []
    for clase in CLASES:
        if clase in detectadas:
            indices = vistas[clase]
            confianza = sum(cuadros[i][clase].confianza for i in indices) / len(indices)
            if mejor in indices:
                caja = cuadros[mejor][clase].caja
            else:
                caja = cuadros[max(indices, key=lambda i: cuadros[i][clase].confianza)][clase].caja
            prendas.append(ResultadoPrenda(clase, True, round(confianza, 4), caja))
        else:
            confianza = sum(c[clase].confianza if clase in c else 0.0 for c in cuadros) / total
            prendas.append(ResultadoPrenda(clase, False, round(confianza, 4), None))

    return ResultadoRafaga(prendas, mejor)


def _elegir_mejor_cuadro(cuadros: list[Cuadro], detectadas: list[str], umbral: float) -> int:
    """El cuadro donde se ven mas prendas detectadas; en empate, el de mas confianza sumada."""

    def puntaje(i: int) -> tuple[int, float]:
        c = cuadros[i]
        vistas = [p for p in detectadas if p in c and c[p].confianza >= umbral]
        return len(vistas), sum(c[p].confianza for p in vistas)

    return max(range(len(cuadros)), key=puntaje)
