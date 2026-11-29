# ModeloMarisqueria

Sistema de verificación automática de equipo de higiene para una marisquería.

Un empleado se identifica con su número en un panel web, el sistema toma una foto con la cámara,
un modelo de detección **YOLO** revisa si trae puestas las tres prendas obligatorias
(**gorra**, **cubrebocas**, **mandil**), guarda el registro con evidencia fotográfica y anuncia por
voz el resultado.

> Proyecto escolar — Práctica final de IA.

## Integrantes

| Nombre | Rol |
|---|---|
| _(pendiente)_ | Panel, servicio IA, app móvil |
| _(pendiente)_ | Dataset y entrenamiento del modelo |

## Arquitectura

```
 ┌──────────────┐        ┌──────────────────┐        ┌───────────────────┐
 │  app-movil   │──HTTP─►│      panel       │──HTTP─►│    servicio-ia    │
 │  (Flutter,   │        │ (ASP.NET Core    │        │ (FastAPI + YOLO)  │
 │   Android)   │        │  Razor Pages)    │◄─JSON──│  gorra/cubrebocas │
 └──────────────┘        └────────┬─────────┘        │  /mandil          │
                                  │                  └───────────────────┘
                                  ▼
                          ┌──────────────┐
                          │  SQL Server  │  registros + ruta de la foto
                          └──────────────┘
```

Flujo de una verificación:

1. El empleado escribe su **número de empleado** en el panel (sin contraseña).
2. El panel toma una foto con la cámara.
3. El panel envía la foto al **servicio-ia**.
4. El servicio corre el modelo YOLO y responde qué prendas detectó.
5. El panel guarda el registro y la foto de evidencia en SQL Server.
6. El panel anuncia por voz el resultado.

_(Pendiente: definir qué papel exacto tiene la app móvil — ¿cámara alterna, consulta de registros?)_

## Estructura del repositorio

| Carpeta | Contenido |
|---|---|
| `panel/` | ASP.NET Core con Razor Pages y SQL Server |
| `servicio-ia/` | Servicio Python con FastAPI que corre el modelo YOLO |
| `app-movil/` | Aplicación Flutter, solo Android |
| `modelo/` | Dataset y entrenamiento del modelo |
| `docs/` | Reporte y evidencias |

## Requisitos

- .NET SDK _(versión pendiente)_
- SQL Server _(edición pendiente)_
- Python 3.13
- Flutter SDK _(versión pendiente)_ y Android SDK
- Cámara web

## Cómo levantar cada componente

### 1. Base de datos

_(Pendiente: script o migraciones, cadena de conexión.)_

### 2. servicio-ia

Requiere Python 3.13. Detalle completo en [`servicio-ia/README.md`](servicio-ia/README.md).

```bash
cd servicio-ia
python -m venv .venv
.venv\Scripts\activate
pip install -r requirements.txt
copy .env.ejemplo .env
uvicorn app.main:app --port 8000
```

Puerto: `8000`. Arranca en **modo simulado** (sin modelo). Para el modelo real: `best.pt` en
`servicio-ia/modelos/` y `MODO_SIMULADO=false` en `.env`.

### 3. panel

```bash
cd panel
# (pendiente) configurar cadena de conexión y URL del servicio-ia
# (pendiente) comando para arrancar el panel
```

Puerto: _(pendiente)_

### 4. app-movil

```bash
cd app-movil
# (pendiente) flutter pub get
# (pendiente) flutter run
```

### 5. modelo

_(Pendiente: cómo se arma el dataset, cómo se entrena y dónde se dejan los pesos resultantes.)_

## Endpoints del servicio-ia

- `POST /detectar`: una o varias imágenes (ráfaga) y un umbral opcional. Devuelve qué prendas
  trae, con confianza, caja y la imagen anotada en base64.
- `GET /salud`: modo (simulado o real) y versión del modelo cargado.

Forma exacta del JSON y lógica de ráfaga en [`servicio-ia/README.md`](servicio-ia/README.md).

## Modelo de datos

_(Pendiente: tablas y columnas, en español.)_

## Cómo trabajamos con git (ramas)

Somos dos personas en carpetas distintas: `modelo/` (dataset y entrenamiento) y el resto
(`panel/`, `servicio-ia/`, `app-movil/`).

- **`main` siempre funciona.** Nadie trabaja directo en ella.
- **Una rama por tarea**, con el prefijo de su carpeta:

  | Prefijo | Para | Ejemplo |
  |---|---|---|
  | `modelo/` | dataset y entrenamiento | `modelo/entrenamiento-v1` |
  | `panel/` | panel web | `panel/registro-empleado` |
  | `ia/` | servicio-ia | `ia/endpoint-verificar` |
  | `movil/` | app móvil | `movil/pantalla-inicio` |
  | `docs/` | reporte y evidencias | `docs/reporte-final` |

- **Ramas cortas:** se integran a `main` en días, no en semanas.
- **Antes de empezar una tarea:**

  ```bash
  git switch main
  git pull
  git switch -c modelo/<tema>
  ```

- **Al terminar:** se sube la rama (`git push -u origin modelo/<tema>`) y se abre un
  **Pull Request** a `main`.
  - Si solo toca su carpeta, lo puede integrar quien lo hizo.
  - Si toca algo compartido (este README, `data.yaml`, el formato de respuesta del servicio-ia),
    lo revisa la otra persona antes de integrarlo.
- **Lo que nos une** es el contrato entre el modelo y el servicio: las clases (`gorra`,
  `cubrebocas`, `mandil`) y el formato del `.pt`. Cualquier cambio ahí se avisa en el PR.

## Archivos grandes: pesos y dataset

Los pesos del modelo, el dataset y las capturas de evidencia **no viven en git** (ver
`.gitignore`). Pesan demasiado y git no está hecho para archivos binarios grandes.

| Qué | Dónde se publica | Enlace |
|---|---|---|
| Pesos entrenados (`*.pt`) | **Release de GitHub** de este repositorio | _(pendiente, cuando exista el primer Release)_ |
| Dataset (imágenes y etiquetas) | **Mendeley Data** | _(pendiente, cuando se publique)_ |
| Capturas de evidencia | No se publican: son fotos de empleados y se quedan en el equipo donde corre el panel | — |

### Pesos: cómo se publican y cómo se descargan

Cada versión del modelo entrenado se sube como archivo adjunto de un Release
(`v1.0`, `v1.1`…), con las métricas del entrenamiento en la descripción.

Para usarlos, descargue el `.pt` del Release, guárdelo como `servicio-ia/modelos/best.pt` y ponga
`MODO_SIMULADO=false` en `servicio-ia/.env`.

### Dataset: cómo se descarga

Descargue el dataset desde Mendeley Data y descomprímalo en `modelo/dataset/`
_(pendiente: estructura de carpetas esperada)_.
