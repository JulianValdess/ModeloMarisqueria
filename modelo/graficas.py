"""Graficas para el reporte, a partir de resultados/<corrida>/results.csv y metricas.json.

Escribe en resultados/graficas/:
- tecnicas_map.png       mAP50-95 por epoca, un panel por tecnica (cada uno compara contra su referencia)
- dropout_brecha.png     brecha de perdida (validacion - entrenamiento) por epoca: sobreajuste
- comparacion_final.png  mAP50-95 final de best.pt por corrida, de mayor a menor

Uso:
    python graficas.py
Las corridas que todavia no existen se saltan.
"""

import csv
import json
import math
import os
import statistics

import matplotlib

matplotlib.use("Agg")  # sin ventana: solo archivos
import matplotlib.pyplot as plt

AQUI = os.path.dirname(os.path.abspath(__file__))
RESULTADOS = os.path.join(AQUI, "resultados")
SALIDA = os.path.join(RESULTADOS, "graficas")

# Cada corrida tiene SIEMPRE el mismo color (paleta categorica en orden fijo) y su propio trazo,
# para que se distinga tambien en blanco y negro o con daltonismo.
ESTILO = {
    "base": ("#257de0", "-", "base (preentrenado)"),
    "desde_cero": ("#f47230", "--", "desde cero"),
    "sin_aumento": ("#00b894", "-.", "sin aumento"),
    "dropout_cabeza_10": ("#f2a600", "--", "Dropout 0.1"),
    "dropout_cabeza_30": ("#ee7fac", ":", "Dropout 0.3"),
    "sin_batchnorm": ("#008a17", ":", "sin BatchNorm"),
    "yolo12m": ("#6a4ce2", "-.", "YOLO12m"),
    "dropout": ("#999999", "-", "parámetro dropout (ignorado)"),
    # Mismo color que su par de la configuracion normal (naranja = con BatchNorm, verde = sin ella);
    # van en su propio panel.
    "desde_cero_lr_bajo": ("#f47230", "--", "desde cero, tasa baja"),
    "sin_batchnorm_lr_bajo": ("#008a17", ":", "sin BatchNorm, tasa baja"),
}
# (titulo, corridas, limites del eje y). Los paneles con una corrida desde cero empiezan en 0
# porque esa curva sale de 0; los demas se acercan a donde estan los datos.
PANELES = [
    ("Aprendizaje transferido", ["base", "desde_cero"], (0, 1)),
    ("Aumento de datos", ["base", "sin_aumento"], (0.6, 0.85)),
    ("Dropout en la cabeza", ["base", "dropout_cabeza_10", "dropout_cabeza_30"], (0.6, 0.85)),
    ("Batch Normalization, configuración normal", ["desde_cero", "sin_batchnorm"], (0, 1)),
    ("Batch Normalization, tasa de aprendizaje baja", ["desde_cero_lr_bajo", "sin_batchnorm_lr_bajo"], (0, 1)),
    ("Arquitectura", ["base", "yolo12m"], (0.6, 0.85)),
]
TEXTO, TEXTO_2, REJILLA = "#191919", "#666666", "#e6e6e6"


def leer(corrida):
    ruta = os.path.join(RESULTADOS, corrida, "results.csv")
    if not os.path.exists(ruta):
        return None
    with open(ruta, encoding="utf-8") as f:
        filas = [{k.strip(): float(v) for k, v in r.items()} for r in csv.DictReader(f)]
    epocas = [int(r["epoch"]) for r in filas]
    mapa = [r["metrics/mAP50-95(B)"] for r in filas]
    brecha = [sum(r[f"val/{k}_loss"] - r[f"train/{k}_loss"] for k in ("box", "cls", "dfl")) for r in filas]
    # Valor final de best.pt (el de las tablas), si la corrida ya termino.
    final, divergio = None, False
    ruta_metricas = os.path.join(RESULTADOS, corrida, "metricas.json")
    if os.path.exists(ruta_metricas):
        with open(ruta_metricas, encoding="utf-8") as f:
            metricas = json.load(f)
        final, divergio = metricas["map50_95"], bool(metricas.get("divergio"))
    # Primera epoca en que la perdida de entrenamiento salio NaN (la red divergio).
    nan = next((e for e, r in zip(epocas, filas) if math.isnan(r["train/box_loss"])), None)
    return dict(epocas=epocas, map=mapa, brecha=brecha, final=final, divergio=divergio, nan=nan)


def ejes_limpios(ax):
    for lado in ("top", "right"):
        ax.spines[lado].set_visible(False)
    for lado in ("left", "bottom"):
        ax.spines[lado].set_color(TEXTO_2)
    ax.tick_params(colors=TEXTO_2, labelsize=9)
    ax.grid(axis="y", color=REJILLA, linewidth=1)
    ax.set_axisbelow(True)


def linea(ax, corrida, x, y):
    color, trazo, etiqueta = ESTILO[corrida]
    ax.plot(x, y, color=color, linestyle=trazo, linewidth=2, label=etiqueta)


def grafica_tecnicas(datos):
    fig, ejes = plt.subplots(3, 2, figsize=(11, 11))
    for ax, (titulo, corridas, limites) in zip(ejes.flat, PANELES):
        hay = [c for c in corridas if datos.get(c)]
        for j, c in enumerate(hay):
            d = datos[c]
            linea(ax, c, d["epocas"], d["map"])
            # Marca de best.pt: el maximo de la curva, con su valor.
            validos = [-1.0 if math.isnan(v) else v for v in d["map"]]  # NaN si la red divergio
            i = validos.index(max(validos))
            ax.plot(d["epocas"][i], d["map"][i], "o", color=ESTILO[c][0], markersize=8,
                    markeredgecolor="white", markeredgewidth=2, zorder=3)
            valor = d["final"] if d["final"] is not None else d["map"][i]
            texto = f"{valor:.3f}"
            if d["divergio"] and d["nan"]:
                texto = f"sin BatchNorm diverge:\npérdida NaN en la época {d['nan']}\n(mAP50-95 {valor:.3f})"
            # Las etiquetas se alternan arriba y abajo de la curva para no encimarse.
            ax.annotate(texto, (d["epocas"][i], d["map"][i]), textcoords="offset points",
                        xytext=(45, 75) if d["divergio"] else (0, 9) if j % 2 == 0 else (0, -18),
                        ha="left" if d["divergio"] else "center", fontsize=9, color=TEXTO, zorder=4,
                        bbox=dict(boxstyle="square,pad=0.15", facecolor="white", edgecolor="none"))
        ax.set_title(titulo, loc="left", fontsize=11, color=TEXTO)
        ax.set_xlabel("época", fontsize=9, color=TEXTO_2)
        ax.set_ylim(*limites)
        ejes_limpios(ax)
        if hay:
            ax.legend(frameon=False, fontsize=9, loc="lower right", labelcolor=TEXTO)
        else:
            ax.text(0.5, 0.5, "sin datos todavía", ha="center", transform=ax.transAxes, color=TEXTO_2)
    for ax in ejes.flat:
        ax.set_ylabel("mAP50-95 en validación", fontsize=9, color=TEXTO_2)
    fig.suptitle("Efecto de cada técnica (validación: personas p02 y p04, nunca vistas al entrenar).\n"
                 "El punto marca la época de best.pt; su número es la validación final.",
                 x=0.01, ha="left", fontsize=12, color=TEXTO)
    fig.tight_layout()
    fig.savefig(os.path.join(SALIDA, "tecnicas_map.png"), dpi=200)
    plt.close(fig)


def grafica_brecha(datos):
    corridas = [c for c in ("base", "dropout_cabeza_10", "dropout_cabeza_30") if datos.get(c)]
    if not corridas:
        return
    fig, ax = plt.subplots(figsize=(9, 4.8))
    for c in corridas:
        # La perdida de validacion brinca mucho al inicio (hasta ~150 en clases): mediana movil
        # de 9 epocas para ver la tendencia.
        b = datos[c]["brecha"]
        suave = [statistics.median(b[max(0, i - 4):i + 5]) for i in range(len(b))]
        linea(ax, c, datos[c]["epocas"], suave)
    ax.axhline(0, color=TEXTO_2, linewidth=1)
    ax.set_ylim(0, 6)
    ax.set_title("Sobreajuste: pérdida de validación menos pérdida de entrenamiento\n"
                 "(mediana móvil de 9 épocas; más arriba = memoriza más el entrenamiento)",
                 loc="left", fontsize=11, color=TEXTO)
    ax.set_xlabel("época", fontsize=9, color=TEXTO_2)
    ax.set_ylabel("brecha de pérdida (cajas + clases + dfl)", fontsize=9, color=TEXTO_2)
    ejes_limpios(ax)
    ax.legend(frameon=False, fontsize=9, labelcolor=TEXTO)
    fig.tight_layout()
    fig.savefig(os.path.join(SALIDA, "dropout_brecha.png"), dpi=200)
    plt.close(fig)


def grafica_final():
    filas = []
    for c in ESTILO:
        ruta = os.path.join(RESULTADOS, c, "metricas.json")
        if os.path.exists(ruta):
            with open(ruta, encoding="utf-8") as f:
                filas.append((ESTILO[c][2], json.load(f)["map50_95"]))
    if not filas:
        return
    filas.sort(key=lambda x: x[1])
    fig, ax = plt.subplots(figsize=(8, 0.5 * len(filas) + 1.2))
    # Una sola serie: un solo color. Barras delgadas y el valor al final de cada una.
    ax.barh([n for n, _ in filas], [v for _, v in filas], height=0.5, color="#257de0")
    for i, (_, v) in enumerate(filas):
        ax.text(v + 0.01, i, f"{v:.3f}", va="center", fontsize=9, color=TEXTO)
    ax.set_xlim(0, 1)
    ax.set_xlabel("mAP50-95 de best.pt en validación", fontsize=9, color=TEXTO_2)
    ax.set_title("Resultado final por corrida", loc="left", fontsize=11, color=TEXTO)
    ejes_limpios(ax)
    ax.grid(axis="y", visible=False)
    ax.grid(axis="x", color=REJILLA, linewidth=1)
    ax.tick_params(axis="y", colors=TEXTO, labelsize=9)
    fig.tight_layout()
    fig.savefig(os.path.join(SALIDA, "comparacion_final.png"), dpi=200)
    plt.close(fig)


def main():
    os.makedirs(SALIDA, exist_ok=True)
    datos = {c: leer(c) for c in ESTILO}
    grafica_tecnicas(datos)
    grafica_brecha(datos)
    grafica_final()
    print("Graficas en", SALIDA)


if __name__ == "__main__":
    main()
