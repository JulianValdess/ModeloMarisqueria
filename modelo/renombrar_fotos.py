"""Copia y renombra las fotos del dataset para subirlas a Roboflow.

Roboflow no conserva las carpetas (persona / estado), asi que esa informacion
se guarda en el nombre de cada foto y en un manifiesto CSV. Con el manifiesto
se hace despues la particion por persona.

Entrada:  <origen>/PersonaN/PersonaN_EstadoX/<foto>.jpg   (no se modifica)
Salida:   <destino>/pNN_eX_<celular>_NNN.jpg
          <manifiesto> con: nombre_nuevo, ruta_original, persona, estado, dispositivo

Uso:
    python renombrar_fotos.py <carpeta FotosChalan> [destino] [manifiesto]
"""

import csv
import os
import re
import shutil
import sys
from datetime import datetime

from PIL import Image

# Carpeta de estado -> numero en el nombre. Trampa = 9.
ESTADOS = {f"Estado{n}": n for n in range(1, 9)} | {"EstadoTrampa": 9}

# Modelo del celular segun EXIF -> nombre corto.
DISPOSITIVOS = {
    "SM-A325M": "galaxya32",
    "iPhone 14": "iphone14",
    "Galaxy A57 5G": "galaxya57",
}

EXTENSIONES = {".jpg", ".jpeg", ".png", ".heic"}


def leer_exif(ruta):
    """Devuelve (modelo del celular, fecha de toma); None si no hay EXIF."""
    exif = Image.open(ruta).getexif()
    modelo = exif.get(272)
    modelo = modelo.strip("\x00 ") if modelo else None
    fecha = exif.get_ifd(0x8769).get(36867) or exif.get(306)
    fecha = datetime.strptime(fecha, "%Y:%m:%d %H:%M:%S") if fecha else None
    return modelo, fecha


def main():
    origen = sys.argv[1]
    aqui = os.path.dirname(os.path.abspath(__file__))
    destino = sys.argv[2] if len(sys.argv) > 2 else os.path.join(aqui, "dataset", "renombradas")
    manifiesto = sys.argv[3] if len(sys.argv) > 3 else os.path.join(aqui, "dataset", "manifiesto.csv")

    if os.path.exists(destino) and os.listdir(destino):
        sys.exit(f"{destino} ya tiene archivos; borrela a mano si quiere regenerarla.")
    os.makedirs(destino, exist_ok=True)

    filas = []
    sin_exif = []
    for carpeta_persona in sorted(os.listdir(origen)):
        persona = int(re.fullmatch(r"Persona(\d+)", carpeta_persona).group(1))
        for carpeta_estado in sorted(os.listdir(os.path.join(origen, carpeta_persona))):
            estado = ESTADOS[carpeta_estado.split("_", 1)[1]]
            ruta_estado = os.path.join(origen, carpeta_persona, carpeta_estado)

            fotos = []
            for archivo in os.listdir(ruta_estado):
                if os.path.splitext(archivo)[1].lower() not in EXTENSIONES:
                    continue
                ruta = os.path.join(ruta_estado, archivo)
                modelo, fecha = leer_exif(ruta)
                if modelo is None:
                    sin_exif.append(ruta)
                fotos.append((fecha or datetime.min, archivo, ruta, modelo))

            # Numeradas en el orden en que se tomaron.
            fotos.sort(key=lambda f: (f[0], f[1]))
            for numero, (_, archivo, ruta, modelo) in enumerate(fotos, start=1):
                if modelo is not None and modelo not in DISPOSITIVOS:
                    sys.exit(f"Celular desconocido '{modelo}' en {ruta}: agreguelo a DISPOSITIVOS.")
                dispositivo = DISPOSITIVOS.get(modelo, "sinexif")
                nombre = f"p{persona:02d}_e{estado}_{dispositivo}_{numero:03d}.jpg"

                if os.path.splitext(archivo)[1].lower() in (".jpg", ".jpeg"):
                    shutil.copy2(ruta, os.path.join(destino, nombre))
                else:
                    # HEIC necesitaria pillow-heif; PNG se convierte con Pillow.
                    Image.open(ruta).convert("RGB").save(os.path.join(destino, nombre), quality=95)

                filas.append({
                    "nombre_nuevo": nombre,
                    "ruta_original": os.path.relpath(ruta, origen).replace("\\", "/"),
                    "persona": persona,
                    "estado": estado,
                    "dispositivo": dispositivo,
                })

    with open(manifiesto, "w", newline="", encoding="utf-8") as f:
        escritor = csv.DictWriter(f, fieldnames=list(filas[0]))
        escritor.writeheader()
        escritor.writerows(filas)

    print(f"Copiadas {len(filas)} fotos a {destino}")
    print(f"Manifiesto: {manifiesto}")
    print(f"Fotos sin EXIF: {len(sin_exif)}")
    for ruta in sin_exif:
        print("  ", ruta)


if __name__ == "__main__":
    main()
