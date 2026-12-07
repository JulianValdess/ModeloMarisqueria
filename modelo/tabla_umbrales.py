"""Tabla de umbrales de confianza (GUIA_ENTRENAMIENTO.md, seccion 8).

Para cada umbral de 0.30 a 0.80 cuenta, sobre las fotos de validacion (p02 y p04,
personas que el modelo no vio), cuantas veces el sistema se equivocaria:

- falso_cumple: le faltaba una prenda obligatoria y el sistema diria «cumple».
  Es el error grave: deja pasar a alguien sin cubrebocas.
- falso_rechazo: traia todo y el sistema diria que le falta algo (solo lo
  manda a repetir la foto).

Se calcula para las dos areas del sistema: Cocina (gorra, cubrebocas y mandil)
y Servicio a mesas (gorra y cubrebocas). La verdad sale de las etiquetas.
Ojo: es por foto suelta; el servicio usa una rafaga de 5 cuadros y pide ver la
prenda en mas de la mitad, lo que filtra errores aislados.

Uso:
    python tabla_umbrales.py [corrida]      (por omision: base)
Escribe resultados/umbrales_<corrida>.csv.
"""

import csv
import glob
import os
import sys

from ultralytics import YOLO

AQUI = os.path.dirname(os.path.abspath(__file__))
CLASES = ["gorra", "cubrebocas", "mandil"]
AREAS = {"cocina": {0, 1, 2}, "servicio_mesas": {0, 1}}
UMBRALES = [round(0.30 + 0.05 * i, 2) for i in range(11)]  # 0.30 ... 0.80


def main():
    corrida = sys.argv[1] if len(sys.argv) > 1 else "base"
    modelo = YOLO(os.path.join(AQUI, "resultados", corrida, "weights", "best.pt"))
    carpeta = os.path.join(AQUI, "dataset", "particion", "val")

    # Una sola inferencia con umbral bajo; despues se prueba cada umbral sobre la
    # mejor confianza de cada prenda en cada foto.
    fotos = []
    for ruta in sorted(glob.glob(os.path.join(carpeta, "images", "*.jpg"))):
        nombre = os.path.splitext(os.path.basename(ruta))[0]
        with open(os.path.join(carpeta, "labels", nombre + ".txt"), encoding="utf-8") as f:
            puestas = {int(l.split()[0]) for l in f if l.strip()}
        r = modelo.predict(ruta, conf=0.01, verbose=False, device=0)[0]
        confianza = {}
        for c, s in zip(r.boxes.cls.tolist(), r.boxes.conf.tolist()):
            confianza[int(c)] = max(s, confianza.get(int(c), 0.0))
        fotos.append((nombre, puestas, confianza))

    filas = []
    for umbral in UMBRALES:
        fila = {"umbral": umbral}
        for indice, clase in enumerate(CLASES):
            vistas = [(indice in p, c.get(indice, 0.0) >= umbral) for _, p, c in fotos]
            fila[f"{clase}_falso_si"] = sum(v and not real for real, v in vistas)
            fila[f"{clase}_no_vista"] = sum(real and not v for real, v in vistas)
        for area, obligatorias in AREAS.items():
            falso_cumple = falso_rechazo = 0
            for _, puestas, confianza in fotos:
                cumple_real = obligatorias <= puestas
                cumple_sistema = all(confianza.get(i, 0.0) >= umbral for i in obligatorias)
                falso_cumple += cumple_sistema and not cumple_real
                falso_rechazo += cumple_real and not cumple_sistema
            fila[f"{area}_falso_cumple"] = falso_cumple
            fila[f"{area}_falso_rechazo"] = falso_rechazo
        filas.append(fila)

    salida = os.path.join(AQUI, "resultados", f"umbrales_{corrida}.csv")
    with open(salida, "w", newline="", encoding="utf-8") as f:
        escritor = csv.DictWriter(f, fieldnames=list(filas[0]))
        escritor.writeheader()
        escritor.writerows(filas)

    for area, obligatorias in AREAS.items():
        cumplen = sum(obligatorias <= p for _, p, _ in fotos)
        print(f"{area}: {cumplen} fotos cumplen y {len(fotos) - cumplen} no, de {len(fotos)}")
    print(f"{len(fotos)} fotos de validacion -> {salida}")
    for fila in filas:
        print(fila)


if __name__ == "__main__":
    main()
