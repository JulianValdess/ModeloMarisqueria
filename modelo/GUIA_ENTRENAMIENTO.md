# Guía de entrenamiento del modelo

**Para:** Maryjose · **Proyecto:** Verificación de equipo de higiene (práctica final IASC)
**Ubicación en el repositorio:** `modelo/GUIA_ENTRENAMIENTO.md`
**Fecha límite de entrega:** miércoles 9 de diciembre

---

## 1. Qué es el proyecto

Sistema de verificación automática de equipo de higiene para una marisquería. Un empleado se
identifica con su número en un panel web, el sistema toma una ráfaga de fotos con la cámara, un
modelo de detección revisa si trae puestas las prendas que su área exige, guarda el registro con
evidencia fotográfica y anuncia el resultado por voz.

**Reparto del trabajo:**

| Persona | Carpeta | Tarea |
|---|---|---|
| Julian | `panel/`, `app-movil/`, `servicio-ia/` | Panel web en .NET, app Flutter, base de datos |
| **Maryjose** | **`modelo/`** | **Dataset, entrenamiento, métricas y pesos** |

No hace falta que toques `panel/` ni `app-movil/`. Julian ya está desarrollando contra un
servicio con respuestas simuladas, así que no te bloquea ni lo bloqueas.

---

## 2. Decisiones ya tomadas

Esto ya está acordado con el equipo y con el profesor; no hace falta volver a discutirlo.

- **Clases, exactamente tres:** `gorra`, `cubrebocas`, `mandil`
  *(era cofia y se cambió a gorra; las fotos ya se tomaron con gorra)*
- **Modelo base: YOLOv8n**, con pesos preentrenados
- **Modelo de comparación: YOLO12m**, que fue la recomendación del profesor
- **Semilla fija: 42**
- **Paro anticipado** con paciencia de 40 épocas, sobre un plan de hasta 500
- **Partición 80 / 20 por persona** (con personas completas quedó en 74 / 26)
- Guardar siempre **`best.pt` y `last.pt`**
- Etiquetado y exportación desde **Roboflow**, en formato YOLO

### Por qué el nano y no el medium como base

El profesor recomendó YOLO12m para equipos potentes. Tu ASUS tiene una **RTX 3050 de 4 GB**,
que es gama de entrada, y YOLO12m tiene 20.2 millones de parámetros contra 3.2 del nano: unas seis
veces más. Con 4 GB hubo que bajar el lote a 4, y tardó 51.5 minutos contra 15.6 de la corrida
`base`.

Además el dataset es chico —siete personas, tres clases, 610 fotos— y un
modelo grande sobre pocos datos memoriza en lugar de generalizar. Y en producción la inferencia
corre en procesador, donde el nano es mucho más rápido.

Por eso: **nano como base, medium como una de las comparaciones**. Medido en validación, el medium
no ganó (mAP50-95 de 0.792 contra 0.799), así que se queda el nano.

---

## 3. El dataset

- **7 personas distintas, 610 fotos**, cada una fotografiada en los 8 estados de cumplimiento más los casos
  trampa
- **3 celulares** (Galaxy A32, iPhone 14 y Galaxy A57), uno por persona
- Encuadre de la cadera para arriba, cámara a la altura del pecho

### Los 8 estados

1. Gorra + cubrebocas + mandil (completo)
2. Sin cubrebocas
3. Sin gorra
4. Sin mandil
5. Solo gorra
6. Solo mandil
7. Solo cubrebocas
8. Sin ninguna prenda

Más casos trampa: cubrebocas en la barbilla, gorra en la mano, mandil colgado del hombro.

### Dos cuidados obligatorios al armar la partición

> **Estos dos puntos deciden si la validación significa algo. Si se hacen mal, el número va a
> salir inflado y el modelo va a fallar en la demostración.**

**Partir por persona, no al azar.** Aparta **dos personas completas** que solo aparezcan en
validación y entrena con las otras cinco. Si la misma persona aparece de los dos lados, el
modelo la reconoce y la validación miente.

**Mantener juntas las copias de una misma toma.** Como de cada pose se tomaron varias fotos
seguidas, hay imágenes casi idénticas. Todas las copias de una toma tienen que caer
del mismo lado de la partición. Si Roboflow las reparte al azar, habrá imágenes casi iguales en
entrenamiento y en validación.

Las fotos vienen organizadas en carpetas por persona y estado, así que las dos cosas se pueden
respetar; solo hay que hacerlo a propósito y no dejar que la herramienta parta sola.

---

## 4. Las diez corridas

Todas con la misma semilla y la misma partición. Cada una se compara contra la corrida de la que
cambia **un solo factor**: esa disciplina es lo que permite atribuir cada diferencia a su causa.

| # | Corrida | Qué cambia | Se compara con | Qué responde |
|---|---|---|---|---|
| 1 | `base` | YOLOv8n con pesos preentrenados | — | Referencia |
| 2 | `desde_cero` | Sin pesos preentrenados | `base` | Aprendizaje transferido |
| 3 | `sin_aumento` | Sin aumento de datos | `base` | Aumento de datos |
| 4 | `dropout` | Parámetro `dropout` de ultralytics | `base` | Demuestra que es inoperante (ver abajo) |
| 5 | `dropout_cabeza_10` | Dropout de 0.1 en la cabeza | `base` | Dropout |
| 6 | `dropout_cabeza_30` | Dropout de 0.3 en la cabeza | `base` | Dropout |
| 7 | `sin_batchnorm` | Sin capas Batch Normalization | `desde_cero` | Batch Normalization (diverge) |
| 8 | `desde_cero_lr_bajo` | Tasa de aprendizaje baja | — | Referencia para la 9 |
| 9 | `sin_batchnorm_lr_bajo` | Sin capas Batch Normalization | `desde_cero_lr_bajo` | Batch Normalization |
| 10 | `yolo12m` | YOLO12m, con lote de 4 | `base` | Arquitectura |

El plan inicial eran cinco (1 a 4 y la 10); las demás se agregaron para medir de verdad el efecto
de Dropout y Batch Normalization.

### El asunto del Dropout

El enunciado pide analizar Dropout, pero **en Ultralytics el parámetro `dropout` solo funciona
para tareas de clasificación**. Su valor por defecto es 0.0 y en detección no hace nada.

No lo ignores: **demuéstralo**. La corrida 4 entrena con `dropout=0.2` y la misma semilla que la
corrida 1; si los resultados salen iguales, eso prueba con evidencia propia que el parámetro es
inoperante en detección. Para analizar Dropout de verdad, las corridas 5 y 6 lo aplican en la
cabeza de detección. En el reporte también se explica que la arquitectura de YOLO usa
**Batch Normalization** como regularización incorporada; su efecto se mide con las corridas 7 a 9.

La mayoría de los equipos va a poner `dropout=0.2`, no va a ver diferencia y lo va a reportar
como si hubiera funcionado. Detectarlo y demostrarlo distingue el trabajo.

---

## 5. Tu equipo: RTX 3050 de 4 GB

### La trampa de la instalación

Si instalas con `pip install ultralytics` a secas, **pip jala la versión de PyTorch para
procesador** y vas a entrenar en CPU sin enterarte. Vas a ver que tarda muchísimo y vas a
pensar que la tarjeta no sirve.

Instala primero PyTorch con soporte CUDA, tomando la línea exacta del selector de pytorch.org, y
después Ultralytics. Antes de lanzar nada, verifica:

```python
import torch
print(torch.cuda.is_available())        # tiene que decir True
print(torch.cuda.get_device_name(0))    # debe decir RTX 3050
```

Si imprime `False`, para todo y arregla la instalación. Y cuando arranque el entrenamiento,
Ultralytics imprime el dispositivo en la primera línea del log: ahí tiene que aparecer la 3050 y
no `CPU`.

### Límites de memoria

- **YOLOv8n a 640 px** entra cómodo con lote de 16
- **YOLO12m a 640 px** necesita lote de 4 (con 8 no cabe). Si sale `CUDA out of memory`,
  baja el lote antes que la resolución
- Conecta la laptop a la corriente, ponla en modo de rendimiento y levántala un poco: dos horas
  de entrenamiento la calientan y si se estrangula por temperatura pierdes tiempo sin notarlo

---

## 6. Qué tienes que entregar

- **`best.pt`** de la corrida ganadora, publicado como **Release de GitHub**
  *(no lo subas al repositorio directamente; el `.gitignore` excluye los `*.pt`)*
- **Métricas de las diez corridas**: mAP@50 y mAP@50-95, globales y **por clase**
- **Recall por clase** — se espera que el cubrebocas sea el más difícil
- **Matriz de confusión** de la corrida ganadora
- **Curvas de pérdida y métricas** por época
- **Los conteos del dataset**: cuántas instancias por clase, y la lista de qué personas quedaron
  en entrenamiento y cuáles en validación
- Un **CSV o JSON** con los resultados de las diez corridas, para armar las tablas del reporte

---

## 7. El contrato con el resto del sistema

El servicio de Python que consume el panel espera exactamente este formato de salida. Si el
modelo o la inferencia producen otra cosa, se ajusta **en el servicio** y nunca en el panel:

```json
{
  "version_modelo": "v1",
  "umbral": 0.5,
  "cuadros_evaluados": 5,
  "detecciones": [
    {"clase": "gorra", "detectado": true, "confianza": 0.91, "caja": [120, 40, 260, 150]},
    {"clase": "cubrebocas", "detectado": false, "confianza": 0.12, "caja": null},
    {"clase": "mandil", "detectado": true, "confianza": 0.88, "caja": [95, 210, 320, 480]}
  ],
  "imagen_anotada_base64": "..."
}
```

Los nombres de las clases tienen que ser exactamente `gorra`, `cubrebocas` y `mandil`, en
minúsculas y sin acentos. Verifícalo en el `data.yaml` que exporte Roboflow antes de entrenar,
porque si ahí salen con otro nombre, el panel no va a reconocer nada.

---

## 8. Pendiente que vas a necesitar resolver con Julian

Cuando termines, hay que **afinar el umbral de confianza**. Los dos errores no cuestan igual:
dejar pasar a alguien sin cubrebocas es mucho peor que mandarlo a repetir la foto. Hace falta una
tabla que, para umbrales de 0.3 a 0.8, reporte cuántas veces el sistema diría *cumple* cuando
faltaba una prenda. Esa tabla va al reporte y con ella se elige el umbral.

---

## Decisiones tomadas

**Dataset (2026-12-03):**

- Entorno en `modelo/.venv` (Python 3.13): **torch 2.15.0+cu132** (CUDA, del índice de
  pytorch.org; el de PyPI es solo CPU) y ultralytics 8.4.221, la misma versión del servicio.
  Entrena en una RTX 3050 de 4 GB.
- **7 personas, 610 fotos JPG, 3 celulares** (p01–p03 Galaxy A32; p04–p05 iPhone 14; p06–p07
  Galaxy A57). Estados `e1`–`e8` y `e9` = trampa.
- `renombrar_fotos.py` copia las fotos a `dataset/renombradas/` como `pNN_eX_celular_NNN.jpg` y
  escribe `dataset/manifiesto.csv` (persona, estado, celular).
- Etiquetado en **Roboflow**, exportado como YOLOv8 con todo en un solo split, Auto-Orient y **sin
  aumento ni resize**. Solo se etiqueta la prenda **bien puesta**: en trampa (barbilla, mano,
  hombro) no hay caja. Roboflow exporta las clases en orden alfabético; `armar_particion.py` las
  renumera a `gorra, cubrebocas, mandil`.
- `correcciones_etiquetas.csv`: 5 cajas que faltaron en Roboflow, agregadas al partir.
- **Validación: p02 y p04** (158 fotos, 26 %); entrenamiento p01, p03, p05, p06 y p07 (452). Con
  personas completas el corte no puede ser 80/20 exacto.

**Corridas (2026-12-05):** `26b_IASC_PF_MaryjoseQuinonesHernandez.py --lista` muestra todas.

- La métrica principal es **mAP50-95 en validación**: mAP50 sale ≈ 1.0 en casi todas y no distingue.
- **Dropout:** el parámetro `dropout` de ultralytics solo aplica a clasificación (la corrida
  `dropout` salió idéntica a `base`). Se aplica de verdad en la cabeza de detección
  (`dropout_cabeza_10` y `_30`), sin cambiar la forma de `best.pt`.
- **Batch Normalization:** `sin_batchnorm` quita las 57 capas BN. Con la configuración normal
  diverge (NaN); la comparación justa es `desde_cero_lr_bajo` contra `sin_batchnorm_lr_bajo`.
- **YOLO12m** con lote 4: con lote 8 no cabe en 4 GB y Windows usa memoria compartida (~5 min por época).
- **Modelo final: `base`** (YOLOv8n preentrenado, mAP50-95 0.799). Con la tabla de umbrales,
  0.55–0.70 no da errores en validación: se recomienda **umbral 0.6** en el servicio. Se eligió con
  las mismas fotos de validación, así que «0 errores» es optimista: falta probarlo con la cámara real.

---

*Documento de trabajo del equipo · 2 de diciembre de 2026*
