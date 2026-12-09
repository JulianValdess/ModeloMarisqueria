# servicio-ia

Servicio en Python con **FastAPI** que expone el modelo YOLO de detección de equipo de higiene
(`gorra`, `cubrebocas`, `mandil`). El panel le manda los cuadros de la cámara y recibe qué
prendas trae la persona, con una imagen anotada como evidencia.

Funciona en **dos modos**, según la variable `MODO_SIMULADO`:

| Modo | Qué hace | Para qué |
|---|---|---|
| `MODO_SIMULADO=true` (por defecto) | No carga ningún modelo. Inventa detecciones al azar pero coherentes y dibuja cajas donde estaría cada prenda. | Desarrollar el panel mientras el modelo se entrena. |
| `MODO_SIMULADO=false` | Carga los pesos de `RUTA_MODELO` con ultralytics y corre la inferencia de verdad. | Uso real, cuando exista `best.pt`. |

## Requisitos

- Python **3.13**
- Unos cientos de MB libres (torch)

## Levantarlo

Desde la carpeta `servicio-ia/`. Solo la primera vez:

```bash
python -m venv .venv
.venv\Scripts\activate          # Windows (en bash: source .venv/Scripts/activate)
pip install -r requirements.txt
copy .env.ejemplo .env          # en bash: cp .env.ejemplo .env
```

Cada vez:

```bash
.venv\Scripts\activate
uvicorn app.main:app --port 8000
```

- Documentación interactiva para probarlo a mano: http://localhost:8000/docs
- Estado: http://localhost:8000/salud

## Cambiar de modo

La configuración se lee del archivo `.env` (o de variables de entorno, que tienen prioridad).

**Cuando llegue `best.pt`:**

1. Descargue el `.pt` del Release de GitHub y guárdelo como `servicio-ia/modelos/best.pt`.
2. En `.env` ponga `MODO_SIMULADO=false` y, si quiere, `VERSION_MODELO=v1.0`.
3. Reinicie el servicio y revise `GET /salud`: debe decir `"modo_simulado": false`,
   `"modelo_cargado": true` y la versión.

Si el archivo no existe, no es un modelo válido o sus clases no son exactamente
`gorra`, `cubrebocas` y `mandil`, el servicio arranca igual, pero `/salud` explica el problema en
`error` y `/detectar` responde **503**.

| Variable | Por defecto | Qué es |
|---|---|---|
| `MODO_SIMULADO` | `true` | Simulado o modelo real |
| `RUTA_MODELO` | `modelos/best.pt` | Pesos (relativa a `servicio-ia/`) |
| `RUTA_MODELO_POSE` | `modelos/yolov8n-pose.pt` | Modelo de pose para `/encuadre` (relativa a `servicio-ia/`) |
| `VERSION_MODELO` | _(vacía)_ | Versión que se reporta; vacía = nombre y fecha del archivo (`best-2026-12-03`) |
| `UMBRAL_CONFIANZA` | `0.6` | Confianza mínima para declarar **presente** una prenda |
| `MAX_IMAGENES` | `10` | Cuadros máximos por petición |
| `SEMILLA_SIMULADO` | _(vacía)_ | Solo simulado: fija el azar para repetir resultados |

**Sobre el umbral:** conviene alto. Decir que alguien cumple cuando no trae cubrebocas es mucho
peor que mandarlo a reintentar: un falso «sí trae» deja pasar un riesgo sanitario; un falso
«no trae» solo cuesta otra foto. El **0.6** lo recomendó Maryjose con `modelo/tabla_umbrales.py`: en
validación (158 fotos), de 0.55 a 0.70 no hubo errores y con 0.5 hubo un falso «cumple» (cabello
rizado detectado como gorra). Falta confirmarlo con la cámara real.

## Endpoints

### `POST /detectar`

Multipart con:

- `imagenes`: uno o varios archivos de imagen (JPEG, PNG…). Varios = una ráfaga.
- `umbral` _(opcional)_: entre 0 y 1; si no se manda, el de la configuración.
- `obligatorias` _(opcional, se repite el campo)_: las prendas que exige el área del empleado,
  p. ej. `gorra` y `cubrebocas` en Servicio a mesas. **Solo cambia la franja de la imagen anotada**,
  para que la evidencia diga lo mismo que el registro del panel. La respuesta sigue trayendo las
  tres prendas. Si no se manda el campo, cuentan las tres; con un solo valor vacío, ninguna.
  Una prenda desconocida da **400**.

```bash
curl -F "imagenes=@foto1.jpg" -F "imagenes=@foto2.jpg" -F "imagenes=@foto3.jpg" -F "umbral=0.6" http://localhost:8000/detectar
```

Respuesta:

```json
{
  "version_modelo": "simulado-0.1",
  "umbral": 0.6,
  "cuadros_evaluados": 3,
  "detecciones": [
    {"clase": "gorra", "detectado": true, "confianza": 0.91, "caja": [120, 40, 260, 150]},
    {"clase": "cubrebocas", "detectado": false, "confianza": 0.12, "caja": null},
    {"clase": "mandil", "detectado": true, "confianza": 0.88, "caja": [95, 210, 320, 480]}
  ],
  "imagen_anotada_base64": "..."
}
```

- `detecciones` trae **siempre las tres prendas**, en ese orden.
- `caja` es `[x1, y1, x2, y2]` en píxeles de la imagen anotada; `null` si no se detectó.
- `imagen_anotada_base64` es un JPEG con una caja verde por prenda detectada y una franja arriba:
  verde «COMPLETO» o roja «FALTA: …», contando solo las `obligatorias`. El panel la guarda como
  evidencia.
- Errores: **400** si un archivo no es imagen o son demasiadas; **422** si falta `imagenes` o el
  umbral está fuera de rango; **503** si el modelo no se cargó.

### `POST /encuadre`

Dice si la persona está bien colocada **antes** de tomar las fotos. Multipart con `imagen` (un cuadro;
basta con 360 px de ancho). No revisa prendas, no guarda nada y no cambia `/detectar`.

```json
{"listo": false, "indicacion": "alejese"}
```

`indicacion`: `listo`, `sin_persona`, `una_persona` (hay más de una), `alejese`, `acerquese`, `centrese`
o `de_frente`. Las reglas y sus límites están en `app/encuadre.py`.

Usa `yolov8n-pose`, un modelo **ya entrenado por ultralytics** que ubica nariz, hombros y cadera: no es el
`best.pt` del proyecto ni reconoce a nadie. Se descarga una vez, con internet y el `.venv` activado:

```bash
python -c "from ultralytics import YOLO; YOLO('modelos/yolov8n-pose.pt')"
```

Si el archivo no está, `/encuadre` responde **503**, `/salud` dice `"encuadre_disponible": false` y la
Estación toma la foto sin revisar la posición. En modo simulado siempre responde `listo`.

### `GET /salud`

```json
{"estado": "ok", "modo_simulado": true, "modelo_cargado": true,
 "version_modelo": "simulado-0.1", "umbral": 0.6,
 "encuadre_disponible": true, "error": null}
```

## Lógica de ráfaga

Con varios cuadros, cada prenda se decide **por mayoría** (protege contra parpadeos y desenfoque):

1. En cada cuadro, una prenda cuenta como vista si su confianza es **≥ umbral**.
2. Queda **detectada** si se vio en **más de la mitad** de los cuadros (2 de 3; 2 de 2; 1 de 2 no).
3. **Confianza** reportada: si quedó detectada, el promedio de los cuadros donde se vio; si no, el
   promedio de su mejor confianza en todos los cuadros, para saber si estuvo cerca.
4. La **imagen anotada** es el cuadro donde se ven más prendas detectadas.

## CORS

Abierto a `http://localhost` y `http://127.0.0.1` en cualquier puerto (también `https`), para que
el panel lo pueda llamar. Otros orígenes se rechazan.

## Pruebas

```bash
.venv\Scripts\activate
pytest
```

Las pruebas del modo real fabrican un `.pt` de YOLO con las tres clases y pesos al azar (sin
internet). No detecta nada útil, pero recorre todo el camino real: cargar los pesos, validar las
clases, correr la inferencia, leer las cajas y responder por el API.

## Estructura

```
servicio-ia/
  app/
    main.py               endpoints, CORS y arranque
    configuracion.py      variables de entorno (.env)
    detector_simulado.py  modo simulado
    detector_yolo.py      modo real (ultralytics)
    rafaga.py             decisión por mayoría
    imagenes.py           lectura de imágenes y dibujo de la evidencia
    esquemas.py           forma del JSON
  pruebas/                pytest
  modelos/                aquí va best.pt (no se sube a git)
```
