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

- .NET SDK 10
- SQL Server Express (instancia `.\SQLEXPRESS`)
- Python 3.13
- Flutter 3.41+ y Android SDK (Android Studio)
- Cámara web

**¿PC nueva sin nada instalado?** Siga [`INSTALACION.md`](INSTALACION.md): instalación paso a paso,
orden de arranque y problemas conocidos.

## Cómo levantar cada componente

### 1. Base de datos

SQL Server **local**, instancia `.\SQLEXPRESS`, base `PanelHigiene`, con autenticación de Windows
(sin usuario ni contraseña). La base se crea con **migraciones de EF Core**.

Solo la primera vez:

```bash
dotnet tool update -g dotnet-ef        # herramienta de migraciones (o "install" si no la tiene)
cd panel/PanelHigiene
cp appsettings.Development.ejemplo.json appsettings.Development.json   # no va en git
```

Crear y aplicar las migraciones:

```bash
cd panel/PanelHigiene
dotnet ef migrations add CreacionInicial -o Datos/Migraciones
dotnet ef database update
```

Al arrancar el panel en modo desarrollo, el sembrador (`Datos/SembradorDatos.cs`) carga
3 áreas, sus requisitos y 8 empleados de prueba si la base está vacía.

Tablas: `Areas`, `Empleados`, `RequisitosArea`, `Verificaciones` y `DetallesVerificacion`.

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

Requiere .NET 10 SDK.

```bash
cd panel/PanelHigiene
dotnet run
```

Abre en `https://localhost:7208` (o `http://localhost:5122`).
La URL del servicio-ia va en `appsettings.json` → `ServicioIa:Url` (por omisión `http://localhost:8000`).

La **API para la app** se documenta y se prueba en `http://localhost:5122/swagger`.

### 4. app-movil

Solo Android. Detalle completo en [`app-movil/README.md`](app-movil/README.md).

```bash
cd app-movil
flutter pub get
flutter run
```

La dirección del panel va en `app-movil/assets/config.json` (`http://10.0.2.2:5122` para el
emulador; la IP de la PC para un teléfono real, con el panel corriendo en `--urls http://0.0.0.0:5122`).

### 5. modelo

Cómo se arma el dataset y cómo se entrena: `INSTALACION.md`, sección 10. Las decisiones y el modelo
elegido: `modelo/GUIA_ENTRENAMIENTO.md`. Los resultados y pesos quedan en `modelo/resultados/` (no va a
git); el `best.pt` elegido se publica como Release.

## Endpoints del servicio-ia

- `POST /detectar`: una o varias imágenes (ráfaga) y un umbral opcional. Devuelve qué prendas
  trae, con confianza, caja y la imagen anotada en base64.
- `GET /salud`: modo (simulado o real) y versión del modelo cargado.

Forma exacta del JSON y lógica de ráfaga en [`servicio-ia/README.md`](servicio-ia/README.md).

## Modelo de datos

| Tabla | Para qué | Columnas |
|---|---|---|
| `Areas` | Áreas de trabajo | Id, Nombre (único), Activa |
| `Empleados` | Quién se verifica | Id, NumeroEmpleado (único), Nombre, Puesto, AreaId, Activo, FechaAlta |
| `RequisitosArea` | Qué prendas exige cada área (un renglón por área y prenda) | Id, AreaId, Clase, Obligatorio |
| `Verificaciones` | Cada revisión frente a la cámara | Id, EmpleadoId, FechaHora, Cumple, RutaImagenAnotada, UmbralUsado, VersionModelo, Dispositivo, CuadrosEvaluados |
| `DetallesVerificacion` | Resultado por prenda de cada verificación | Id, VerificacionId, Clase, Detectado, Confianza, CoordenadasCaja (JSON) |

- `Clase` se guarda como texto y solo admite `gorra`, `cubrebocas` o `mandil`.
- Índices para los tableros: `Verificaciones(FechaHora)` y `Verificaciones(EmpleadoId)`.
- Borrar un área no borra a sus empleados, y borrar un empleado no borra su historial (la base
  lo impide). Borrar una verificación sí borra sus detalles.

## API del panel (para la app móvil)

La app **nunca** habla con el servicio de Python: todo pasa por esta API. Documentación interactiva en
`/swagger`. Sin autenticación (proyecto escolar): la identificación es solo por número de empleado.

| Método y ruta | Para qué |
|---|---|
| `GET /api/empleados/{numeroEmpleado}` | Datos del empleado y las prendas que exige su área |
| `GET /api/empleados/{numeroEmpleado}/verificaciones?desde=&hasta=&pagina=&tamanoPagina=` | Su historial, paginado |
| `GET /api/empleados/{numeroEmpleado}/resumen` | Racha (días seguidos en que su **última** verificación del día cumplió), cumplimiento del mes y resultado de hoy |
| `GET /api/supervision/turno-actual?areaId=` | Quién ya pasó el chequeo hoy y quién no |
| `GET /api/tableros/resumen?desde=&hasta=&areaId=` | Los indicadores de la pantalla de Tableros |
| `POST /api/verificaciones` | Verifica desde el celular (`numeroEmpleado`, `dispositivo`, `imagenes`): igual que la Estación |
| `GET /api/verificaciones/{id}` | Una verificación |
| `GET /api/verificaciones/{id}/imagen` | Su imagen anotada (evidencia) |

Errores en formato ProblemDetails, con el mensaje en `detail`. Si el servicio de detección no
responde, el POST devuelve 503 y **no guarda nada**.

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

### Clonar se hace UNA sola vez; después, `git pull`

No hace falta volver a clonar cuando la otra persona sube cambios. En la carpeta que ya tiene:

```bash
git switch main
git pull                 # trae todo lo que ya se integró a main
```

Si ese día cambió el modelo, además descargue el `.pt` nuevo del Release (ver «Pesos» abajo). Si
`git pull` se queja de cambios sin guardar, primero haga commit de lo suyo en su rama (o
`git stash`), y luego vuelva a intentarlo.

### Lista para cuando termine sus cambios (para que el otro solo haga `git pull`)

1. Todo en **su rama** (`modelo/<tema>`, `panel/<tema>`…), nunca directo en `main`.
2. **Antes de subir**, traiga lo último de `main` a su rama y compruebe que sigue funcionando:

   ```bash
   git switch main && git pull
   git switch modelo/<tema>
   git merge main            # si hay conflictos, se resuelven aquí, en su rama
   ```

3. Commit con un mensaje que diga qué cambió y por qué, y suba la rama:
   `git push -u origin modelo/<tema>`.
4. En GitHub abra el **Pull Request** a `main`, revise que diga «Able to merge» y oprima
   **Merge pull request** (si toca algo compartido, primero que lo revise la otra persona).
5. **Archivos grandes fuera de git:** los pesos (`best.pt`) se suben como **Release** nuevo
   (`v1.0`, `v1.1`…) con sus métricas; el dataset a Mendeley Data. En el PR anote la versión del Release.
6. Si cambió algo de la instalación (un programa, una versión, un paso, una variable), actualice
   [`INSTALACION.md`](INSTALACION.md) en el mismo PR.
7. Avise a la otra persona: «ya está en main». Ella solo hace `git switch main && git pull`.
8. Borre la rama ya integrada (GitHub ofrece el botón **Delete branch** después del merge).

## Archivos grandes: pesos y dataset

Los pesos del modelo, el dataset y las capturas de evidencia **no viven en git** (ver
`.gitignore`). Pesan demasiado y git no está hecho para archivos binarios grandes.

| Qué | Dónde se publica | Enlace |
|---|---|---|
| Pesos entrenados (`*.pt`) | **Release de GitHub** de este repositorio | [v1.0](https://github.com/JulianValdess/ModeloMarisqueria/releases/tag/v1.0) |
| Dataset (imágenes y etiquetas) | **Mendeley Data** | <https://doi.org/10.17632/jxyfx9rxwm.1> |
| Capturas de evidencia | No se publican: son fotos de empleados y se quedan en el equipo donde corre el panel | — |

### Pesos: cómo se publican y cómo se descargan

Cada versión del modelo entrenado se sube como archivo adjunto de un Release
(`v1.0`, `v1.1`…), con las métricas del entrenamiento en la descripción.

Para usarlos, descargue el `.pt` del Release en `servicio-ia/modelos/best.pt`, desde la raíz del
repositorio:

```powershell
gh release download v1.0 --repo JulianValdess/ModeloMarisqueria --pattern best.pt --dir servicio-ia/modelos
```

En `servicio-ia/.env` ponga `MODO_SIMULADO=false` y `VERSION_MODELO=v1.0`, y reinicie el servicio.

### Dataset: cómo se descarga

Descargue el dataset desde [Mendeley Data](https://doi.org/10.17632/jxyfx9rxwm.1) y descomprímalo en `modelo/dataset/`
_(pendiente: estructura de carpetas esperada)_.
