"""Arma la particion entrenamiento / validacion POR PERSONA a partir de la
exportacion de Roboflow (formato YOLOv8, todo en train/).

- Cruza cada imagen con dataset/manifiesto.csv por su nombre (pNN_eX_celular_NNN).
- Las personas de VALIDACION van completas a val/; las demas, a train/.
  Asi una persona (y todas las copias de una misma toma) nunca queda de los
  dos lados.
- Renumera las clases al orden del proyecto: gorra, cubrebocas, mandil
  (Roboflow las exporta en orden alfabetico).
- Agrega las cajas de correcciones_etiquetas.csv.
- Escribe dataset/particion/{train,val}/{images,labels}, data.yaml y particion.csv.

Uso:
    python armar_particion.py [exportacion_roboflow] [salida]
"""

import ast
import csv
import os
import re
import shutil
import sys
from collections import Counter


CLASES = ["gorra", "cubrebocas", "mandil"]

# Personas apartadas solo para validacion (decision de Maryjose, 2026-12-03):
# p02 (Galaxy A32, trae los 9 estados) y p04 (iPhone 14). No son dos hermanos
# y vienen de sesiones distintas.
VALIDACION = {2, 4}

# Prendas bien puestas que debe tener cada estado (9 = trampa: ninguna).
ESPERADO = {
    1: {"gorra", "cubrebocas", "mandil"}, 2: {"gorra", "mandil"},
    3: {"cubrebocas", "mandil"}, 4: {"gorra", "cubrebocas"}, 5: {"gorra"},
    6: {"mandil"}, 7: {"cubrebocas"}, 8: set(), 9: set(),
}

AQUI = os.path.dirname(os.path.abspath(__file__))


def leer_csv(ruta):
    with open(ruta, encoding="utf-8") as f:
        return list(csv.DictReader(f))


def main():
    origen = sys.argv[1] if len(sys.argv) > 1 else os.path.join(AQUI, "dataset", "roboflow_v1")
    salida = sys.argv[2] if len(sys.argv) > 2 else os.path.join(AQUI, "dataset", "particion")
    if os.path.exists(salida):
        sys.exit(f"{salida} ya existe; borrela a mano si quiere regenerarla.")

    # Clases de Roboflow -> indice del proyecto.
    with open(os.path.join(origen, "data.yaml"), encoding="utf-8") as f:
        linea = next(l for l in f if l.startswith("names:"))
    nombres_rf = ast.literal_eval(linea.split(":", 1)[1].strip())
    if sorted(nombres_rf) != sorted(CLASES):
        sys.exit(f"Las clases de Roboflow son {nombres_rf}; se esperaban exactamente {CLASES}.")
    reindice = {i: CLASES.index(n) for i, n in enumerate(nombres_rf)}

    manifiesto = {r["nombre_nuevo"][:-4]: r for r in leer_csv(os.path.join(AQUI, "dataset", "manifiesto.csv"))}
    correcciones = {}
    for r in leer_csv(os.path.join(AQUI, "correcciones_etiquetas.csv")):
        correcciones.setdefault(r["nombre"], []).append(r)

    carpeta_img = os.path.join(origen, "train", "images")
    filas, avisos = [], []
    for archivo in sorted(os.listdir(carpeta_img)):
        m = re.match(r"(p\d\d_e\d_[a-z0-9]+_\d{3})_jpg\.rf\.", archivo)
        if not m or m.group(1) not in manifiesto:
            sys.exit(f"{archivo} no esta en el manifiesto.")
        base = m.group(1)
        dato = manifiesto[base]
        persona, estado = int(dato["persona"]), int(dato["estado"])
        conjunto = "val" if persona in VALIDACION else "train"

        # Etiquetas con las clases ya renumeradas.
        with open(os.path.join(origen, "train", "labels", archivo[:-4] + ".txt"), encoding="utf-8") as f:
            cajas = [l.split() for l in f.read().splitlines() if l.strip()]
        cajas = [[str(reindice[int(c[0])])] + c[1:] for c in cajas]
        for corr in correcciones.pop(base, []):
            indice = str(CLASES.index(corr["clase"]))
            if any(c[0] == indice for c in cajas):
                avisos.append(f"{base}: ya trae {corr['clase']}, no se agrega la correccion")
                continue
            cajas.append([indice, corr["x_centro"], corr["y_centro"], corr["ancho"], corr["alto"]])

        presentes = {CLASES[int(c[0])] for c in cajas}
        if presentes != ESPERADO[estado]:
            avisos.append(f"{base}: tiene {sorted(presentes)} y el estado {estado} espera {sorted(ESPERADO[estado])}")

        # Se guarda con el nombre limpio (sin el sufijo .rf. de Roboflow).
        for sub in ("images", "labels"):
            os.makedirs(os.path.join(salida, conjunto, sub), exist_ok=True)
        shutil.copy2(os.path.join(carpeta_img, archivo), os.path.join(salida, conjunto, "images", base + ".jpg"))
        with open(os.path.join(salida, conjunto, "labels", base + ".txt"), "w", encoding="utf-8") as f:
            f.write("".join(" ".join(c) + "\n" for c in cajas))

        filas.append({**dato, "nombre_roboflow": archivo, "conjunto": conjunto,
                      **{c: sum(1 for k in cajas if CLASES[int(k[0])] == c) for c in CLASES}})

    if correcciones:
        sys.exit(f"Correcciones de imagenes que no vinieron: {list(correcciones)}")
    personas = {c: {int(f["persona"]) for f in filas if f["conjunto"] == c} for c in ("train", "val")}
    assert not personas["train"] & personas["val"], "una persona quedo en los dos lados"

    with open(os.path.join(salida, "data.yaml"), "w", encoding="utf-8") as f:
        ruta = os.path.abspath(salida).replace("\\", "/")
        f.write(f"path: {ruta}\ntrain: train/images\nval: val/images\nnames:\n")
        f.write("".join(f"  {i}: {n}\n" for i, n in enumerate(CLASES)))
    with open(os.path.join(salida, "particion.csv"), "w", newline="", encoding="utf-8") as f:
        escritor = csv.DictWriter(f, fieldnames=list(filas[0]))
        escritor.writeheader()
        escritor.writerows(filas)

    # Resumen para el reporte.
    for conjunto in ("train", "val"):
        sel = [f for f in filas if f["conjunto"] == conjunto]
        inst = {c: sum(f[c] for f in sel) for c in CLASES}
        estados = Counter(int(f["estado"]) for f in sel)
        print(f"{conjunto:5}: personas {sorted(personas[conjunto])}, {len(sel)} fotos "
              f"({100 * len(sel) / len(filas):.0f} %), instancias {inst}")
        print(f"       fotos por estado {dict(sorted(estados.items()))}")
    print("Avisos:", avisos or "ninguno")
    print("Listo:", salida)


if __name__ == "__main__":
    main()
