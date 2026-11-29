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
- Python _(versión pendiente)_
- Flutter SDK _(versión pendiente)_ y Android SDK
- Cámara web

## Cómo levantar cada componente

### 1. Base de datos

_(Pendiente: script o migraciones, cadena de conexión.)_

### 2. servicio-ia

```bash
cd servicio-ia
# (pendiente) crear entorno virtual e instalar dependencias
# (pendiente) colocar los pesos del modelo (*.pt) — no van en git
# (pendiente) comando para arrancar el servicio
```

Puerto: _(pendiente)_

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

_(Pendiente.)_

## Modelo de datos

_(Pendiente: tablas y columnas, en español.)_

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

Para usarlos, descargue el `.pt` del Release y colóquelo en `servicio-ia/` _(pendiente: ruta exacta
y nombre del archivo)_.

### Dataset: cómo se descarga

Descargue el dataset desde Mendeley Data y descomprímalo en `modelo/dataset/`
_(pendiente: estructura de carpetas esperada)_.
