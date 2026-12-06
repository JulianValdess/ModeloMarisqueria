"""Las corridas de la practica final (ver GUIA_ENTRENAMIENTO.md, seccion 4).

Todas usan la misma particion por persona, semilla 42 y paro anticipado con
paciencia 40 sobre un plan de 500 epocas. Cada corrida cambia UN solo factor
respecto a su referencia, para poder atribuirle la diferencia.

    base               YOLOv8n con pesos preentrenados (referencia)
    desde_cero         YOLOv8n sin pesos preentrenados        -> aprendizaje transferido
    sin_aumento        YOLOv8n sin aumento de datos           -> aumento de datos
    dropout            YOLOv8n con el parametro dropout=0.2   -> demuestra que ultralytics lo ignora en deteccion
    dropout_cabeza_10  base + Dropout real en la cabeza, p=0.1 -> Dropout
    dropout_cabeza_30  base + Dropout real en la cabeza, p=0.3 -> Dropout (efecto de la intensidad)
    sin_batchnorm      desde_cero sin capas BatchNorm         -> Batch Normalization (diverge: NaN)
    desde_cero_lr_bajo     desde_cero con tasa baja y sin AMP   -> referencia justa para la siguiente
    sin_batchnorm_lr_bajo  lo mismo sin capas BatchNorm         -> Batch Normalization
    yolo12m            YOLO12m con la configuracion de base   -> arquitectura

Uso (desde modelo/, con el .venv activado):
    python 26b_IASC_PF_MaryjoseQuinonesHernandez.py --lista           muestra las corridas y su estado
    python 26b_IASC_PF_MaryjoseQuinonesHernandez.py base              una corrida
    python 26b_IASC_PF_MaryjoseQuinonesHernandez.py base desde_cero   varias, en orden
    python 26b_IASC_PF_MaryjoseQuinonesHernandez.py --resumen         solo regenera resultados/resumen.csv
    python 26b_IASC_PF_MaryjoseQuinonesHernandez.py --retomar yolo12m sigue una corrida interrumpida

Cada corrida deja en resultados/<nombre>/: weights/best.pt y last.pt, curvas por
epoca (results.csv, results.png), matriz de confusion y metricas.json.
"""

import argparse
import csv
import json
import math
import os
import sys
import time

import torch
import torch.nn.functional as F
from torch import nn
from ultralytics import YOLO
from ultralytics.models.yolo.detect import DetectionTrainer
from ultralytics.nn.modules import Conv

AQUI = os.path.dirname(os.path.abspath(__file__))
DATOS = os.path.join(AQUI, "dataset", "particion", "data.yaml")
RESULTADOS = os.path.join(AQUI, "resultados")
CLASES = ["gorra", "cubrebocas", "mandil"]

# Igual para todas las corridas.
COMUNES = dict(
    data=DATOS,
    epochs=500,
    patience=40,
    seed=42,
    deterministic=True,
    imgsz=640,
    batch=16,
    device=0,
    workers=4,
    cache="ram",  # 452 fotos a 640 px caben en memoria y no se decodifican cada epoca
    project=RESULTADOS,
    exist_ok=False,
    plots=True,
)

# Todo el aumento de datos de deteccion apagado (lo demas ya vale 0 por omision).
SIN_AUMENTO = dict(hsv_h=0.0, hsv_s=0.0, hsv_v=0.0, translate=0.0, scale=0.0, fliplr=0.0, mosaic=0.0)

# Desde cero con una tasa de aprendizaje mas baja que la automatica (AdamW 0.001429) y sin AMP.
LR_BAJO = dict(pretrained=False, optimizer="AdamW", lr0=0.0002, amp=False)

CORRIDAS = {
    "base": dict(modelo="yolov8n.pt", ajustes={}),
    "desde_cero": dict(modelo="yolov8n.yaml", ajustes=dict(pretrained=False)),
    "sin_aumento": dict(modelo="yolov8n.pt", ajustes=SIN_AUMENTO),
    "dropout": dict(modelo="yolov8n.pt", ajustes=dict(dropout=0.2)),
    "dropout_cabeza_10": dict(modelo="yolov8n.pt", ajustes={}, dropout_cabeza=0.1),
    "dropout_cabeza_30": dict(modelo="yolov8n.pt", ajustes={}, dropout_cabeza=0.3),
    "sin_batchnorm": dict(modelo="yolov8n.yaml", ajustes=dict(pretrained=False), sin_batchnorm=True),
    # Sin BatchNorm la configuracion normal diverge (NaN en la epoca 9, se probo el 2026-12-05).
    # Comparacion justa: lo minimo para que entrene sin BatchNorm (tasa de aprendizaje ~7 veces menor
    # y precision completa, sin AMP), aplicado IGUAL a la red con y sin BatchNorm.
    "desde_cero_lr_bajo": dict(modelo="yolov8n.yaml", ajustes=LR_BAJO),
    "sin_batchnorm_lr_bajo": dict(modelo="yolov8n.yaml", ajustes=LR_BAJO, sin_batchnorm=True),
    # 4 GB de video: con lote 8 no cabe y Windows usa memoria compartida (~5 min por epoca,
    # se probo el 2026-12-05); con lote 4 cabe en la tarjeta.
    "yolo12m": dict(modelo="yolo12m.pt", ajustes=dict(batch=4)),
}


def dropout_en_cabeza(p):
    """Devuelve un callback que pone Dropout(p) a la entrada de las 6 convoluciones finales de la
    cabeza de deteccion (3 escalas x rama de cajas y rama de clases).

    ultralytics no trae capas de Dropout en deteccion, asi que se agrega con un "hook": una funcion
    que corre justo antes de cada convolucion, sin cambiar los pesos ni sus nombres. Se pone al
    final de la preparacion (on_pretrain_routine_end), despues de que ultralytics copia la red para
    su promedio EMA; best.pt y last.pt se guardan de esa copia, asi que salen como un YOLOv8n normal
    y el servicio los carga sin cambios. Como cualquier Dropout, solo actua al entrenar: al validar
    y al predecir no apaga nada.
    """
    def agregar(entrenador):
        cabeza = entrenador.model.model[-1]
        finales = [rama[-1] for rama in list(cabeza.cv2) + list(cabeza.cv3)]
        assert all(isinstance(c, nn.Conv2d) for c in finales), "la cabeza no tiene la forma esperada"
        for conv in finales:
            conv.register_forward_pre_hook(lambda capa, entrada: (F.dropout(entrada[0], p, capa.training),))
        print(f"Dropout p={p} agregado a {len(finales)} convoluciones de la cabeza")
    return agregar


def quitar_batchnorm(modelo):
    """Quita la BatchNorm de todas las capas Conv: cada Conv2d (sin sesgo) + BatchNorm2d pasa a ser
    una Conv2d con sesgo, que es como queda una capa ya "fusionada". Se borra el atributo bn y se usa
    forward_fuse, asi validar, guardar y cargar el modelo funcionan igual que siempre."""
    cambiadas = 0
    for m in modelo.modules():
        if isinstance(m, Conv) and hasattr(m, "bn"):
            c = m.conv
            m.conv = nn.Conv2d(c.in_channels, c.out_channels, c.kernel_size, c.stride, c.padding,
                               dilation=c.dilation, groups=c.groups, bias=True)
            del m.bn
            m.forward = m.forward_fuse  # activacion(conv(x)), sin normalizar
            cambiadas += 1
    return cambiadas


class EntrenadorSinBatchnorm(DetectionTrainer):
    """Igual al entrenador de deteccion, pero arma la red sin BatchNorm antes de crear el optimizador."""

    def get_model(self, cfg=None, weights=None, verbose=True):
        # Primero se quita la BatchNorm y DESPUES se cargan los pesos (al retomar, los de last.pt ya
        # vienen sin BatchNorm). Al reves, las capas nuevas quedarian con pesos al azar.
        modelo = super().get_model(cfg, None, verbose)
        print(f"BatchNorm quitada de {quitar_batchnorm(modelo)} capas Conv")
        if weights:
            modelo.load(weights)
        return modelo


def preparar(modelo, corrida):
    """Agrega a la corrida lo que no se puede pedir con un parametro de ultralytics."""
    extra = {}
    if corrida.get("dropout_cabeza"):
        modelo.add_callback("on_pretrain_routine_end", dropout_en_cabeza(corrida["dropout_cabeza"]))
    if corrida.get("sin_batchnorm"):
        extra["trainer"] = EntrenadorSinBatchnorm
    return extra


def revisar_gpu():
    """Se detiene si no hay GPU: entrenar en CPU tardaria dias sin avisar."""
    if not torch.cuda.is_available():
        sys.exit("torch no ve la GPU (torch.cuda.is_available() es False). Revise la instalacion.")
    print(f"GPU: {torch.cuda.get_device_name(0)} | torch {torch.__version__}")


def contar_capas(modelo):
    """Cuantas capas de Dropout y BatchNorm trae la red (evidencia para el reporte)."""
    capas = list(modelo.model.modules())
    return {
        "capas_dropout": sum(isinstance(m, torch.nn.Dropout) for m in capas),
        "capas_batchnorm": sum(isinstance(m, torch.nn.BatchNorm2d) for m in capas),
        "parametros": sum(p.numel() for p in modelo.model.parameters()),
    }


def mejor_epoca(carpeta):
    """Epoca de best.pt y total entrenado. En ultralytics 8.4 best.pt es la de mayor mAP50-95."""
    with open(os.path.join(carpeta, "results.csv"), encoding="utf-8") as f:
        filas = [{k.strip(): v for k, v in r.items()} for r in csv.DictReader(f)]
    fitness = [float(r["metrics/mAP50-95(B)"]) for r in filas]
    fitness = [-1.0 if math.isnan(x) else x for x in fitness]  # una corrida que divergio deja NaN
    return int(filas[fitness.index(max(fitness))]["epoch"]), len(filas)


def perdidas(carpeta, epoca):
    """Perdida total (cajas + clases + dfl) de entrenamiento y de validacion en la mejor epoca.
    La brecha (validacion - entrenamiento) mide el sobreajuste: es lo que el Dropout busca reducir.
    Ojo: la de entrenamiento se mide con aumento de datos y con el Dropout encendido."""
    with open(os.path.join(carpeta, "results.csv"), encoding="utf-8") as f:
        fila = next(r for r in csv.DictReader(f) if int(r["epoch"]) == epoca)
    entrena = sum(float(fila[f"train/{k}_loss"]) for k in ("box", "cls", "dfl"))
    valida = sum(float(fila[f"val/{k}_loss"]) for k in ("box", "cls", "dfl"))
    return dict(perdida_entrenamiento=entrena, perdida_validacion=valida, brecha_perdida=valida - entrena)


def entrenar(nombre, retomar=False):
    corrida = CORRIDAS[nombre]
    carpeta = os.path.join(RESULTADOS, nombre)
    ultimo = os.path.join(carpeta, "weights", "last.pt")
    if retomar and not os.path.exists(ultimo):
        sys.exit(f"No hay {ultimo} para retomar.")
    if not retomar and os.path.exists(carpeta):
        sys.exit(f"Ya existe {carpeta}. Borrela o renombrela si quiere repetir la corrida, "
                 "o use --retomar si se interrumpio.")

    aviso = " (retomada desde last.pt)" if retomar else ""
    print(f"\n===== Corrida {nombre}: {corrida['modelo']} {corrida['ajustes']}{aviso} =====")
    inicio = time.time()
    divergio = None
    try:
        if retomar:
            # Sigue en la epoca donde se quedo, con los ajustes guardados en last.pt.
            modelo = YOLO(ultimo)
            modelo.train(resume=True, **preparar(modelo, corrida))
        else:
            modelo = YOLO(corrida["modelo"])
            modelo.train(**{**COMUNES, **corrida["ajustes"], "name": nombre}, **preparar(modelo, corrida))
    except RuntimeError as error:
        # ultralytics se rinde si la perdida sale NaN/Inf varias epocas seguidas (la red diverge).
        # Eso es un resultado del experimento (p. ej. sin BatchNorm), no un fallo: se registra.
        if "NaN" not in str(error):
            raise
        divergio = str(error)
        print(f"La corrida {nombre} divergio: {divergio}")
    minutos = (time.time() - inicio) / 60
    if retomar:
        # Tiempo de todas las sesiones juntas, segun la columna time de results.csv.
        with open(os.path.join(carpeta, "results.csv"), encoding="utf-8") as f:
            minutos = float(list(csv.DictReader(f))[-1]["time"]) / 60

    # Validacion final con best.pt, igual para todas las corridas.
    mejor = YOLO(os.path.join(carpeta, "weights", "best.pt"))
    capas = contar_capas(mejor)  # de la red que de verdad se entreno (sin_batchnorm: 0 BatchNorm)
    m = mejor.val(data=DATOS, split="val", imgsz=640, batch=COMUNES["batch"], device=0,
                  project=carpeta, name="val_best", plots=True)
    por_clase = {}
    for i, indice in enumerate(m.box.ap_class_index):
        p, r, ap50, ap = m.box.class_result(i)
        por_clase[CLASES[int(indice)]] = dict(precision=p, recall=r, map50=ap50, map50_95=ap)

    epoca, epocas = mejor_epoca(carpeta)
    metricas = dict(
        corrida=nombre, modelo=corrida["modelo"], ajustes=corrida["ajustes"], retomada=retomar,
        dropout_cabeza=corrida.get("dropout_cabeza", 0.0), sin_batchnorm=corrida.get("sin_batchnorm", False),
        divergio=divergio,
        **capas, **perdidas(carpeta, epoca),
        epocas_entrenadas=epocas, mejor_epoca=epoca, minutos=round(minutos, 1),
        precision=m.box.mp, recall=m.box.mr, map50=m.box.map50, map50_95=m.box.map,
        por_clase=por_clase,
    )
    with open(os.path.join(carpeta, "metricas.json"), "w", encoding="utf-8") as f:
        json.dump(metricas, f, indent=2, ensure_ascii=False, default=float)
    print(f"Listo {nombre}: mAP50 {m.box.map50:.3f}, mAP50-95 {m.box.map:.3f}, {minutos:.0f} min")


def resumen():
    """Junta metricas.json de todas las corridas en resultados/resumen.csv (tablas del reporte)."""
    filas = []
    for nombre in CORRIDAS:
        ruta = os.path.join(RESULTADOS, nombre, "metricas.json")
        if not os.path.exists(ruta):
            continue
        with open(ruta, encoding="utf-8") as f:
            m = json.load(f)
        fila = {k: m[k] for k in ("corrida", "modelo", "parametros", "capas_dropout", "capas_batchnorm")}
        fila["dropout_cabeza"] = m.get("dropout_cabeza", 0.0)
        fila["sin_batchnorm"] = m.get("sin_batchnorm", False)
        fila.update({k: m[k] for k in ("epocas_entrenadas", "mejor_epoca", "minutos",
                                       "precision", "recall", "map50", "map50_95")})
        fila.update(perdidas(os.path.join(RESULTADOS, nombre), m["mejor_epoca"]))
        for clase in CLASES:
            for k, v in m["por_clase"].get(clase, {}).items():
                fila[f"{clase}_{k}"] = v
        filas.append(fila)
    if not filas:
        print("Todavia no hay corridas terminadas.")
        return
    os.makedirs(RESULTADOS, exist_ok=True)
    with open(os.path.join(RESULTADOS, "resumen.csv"), "w", newline="", encoding="utf-8") as f:
        escritor = csv.DictWriter(f, fieldnames=list(filas[0]))
        escritor.writeheader()
        escritor.writerows(filas)
    print(f"resultados/resumen.csv con {len(filas)} corridas")


def main():
    parser = argparse.ArgumentParser(description="Corridas del modelo de higiene")
    parser.add_argument("corridas", nargs="*", metavar="corrida",
                        help=f"una o varias de: {', '.join(CORRIDAS)}")
    parser.add_argument("--lista", action="store_true", help="muestra las corridas y si ya se hicieron")
    parser.add_argument("--resumen", action="store_true", help="solo regenera resultados/resumen.csv")
    parser.add_argument("--retomar", action="store_true",
                        help="sigue una corrida interrumpida desde su weights/last.pt")
    args = parser.parse_args()
    desconocidas = [c for c in args.corridas if c not in CORRIDAS]
    if desconocidas:
        parser.error(f"corrida desconocida {desconocidas}; las validas son: {', '.join(CORRIDAS)}")

    if args.lista or not (args.corridas or args.resumen):
        for nombre, c in CORRIDAS.items():
            hecha = os.path.exists(os.path.join(RESULTADOS, nombre, "metricas.json"))
            print(f"  {'[hecha]' if hecha else '[ -   ]'} {nombre:22} {c['modelo']:13} {c['ajustes']}")
        return
    if args.resumen:
        resumen()
        return

    if not os.path.exists(DATOS):
        sys.exit(f"No existe {DATOS}: corra antes armar_particion.py")
    revisar_gpu()
    for nombre in args.corridas:
        entrenar(nombre, args.retomar)
        resumen()


if __name__ == "__main__":
    main()
