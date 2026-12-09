# CLAUDE.md — ModeloMarisqueria

Contexto del proyecto para Claude Code. Léelo antes de cualquier tarea.

## Qué es

Proyecto escolar (Práctica final de IA): sistema de verificación automática de equipo de higiene
para una marisquería.

Un empleado se identifica con su número en un panel web, el sistema toma una foto con la cámara,
un modelo de detección **YOLO** revisa si trae puestas las tres prendas obligatorias
(**gorra**, **cubrebocas**, **mandil**), guarda el registro con evidencia fotográfica y anuncia por
voz el resultado.

## Componentes

| Carpeta | Qué es |
|---|---|
| `panel/` | ASP.NET Core con Razor Pages, base de datos SQL Server |
| `servicio-ia/` | Servicio Python con FastAPI que corre el modelo YOLO |
| `app-movil/` | Aplicación Flutter, solo Android |
| `modelo/` | Dataset y entrenamiento del modelo (lo trabaja otra persona) |
| `docs/` | Reporte y evidencias |

Cada quien trabaja solo su carpeta (ver «Reparto por carpeta»): `modelo/` es de Maryjose y lo
demás de Julián. **Para saber con quién trabajas**, revisa `git config user.name`: `JulianValdess`
es Julián y `Mxryz` es Maryjose; si no es ninguno, pregunta. Con Maryjose, `modelo/` es tu carpeta
(ver «Modelo (`modelo/`)»); con Julián, no la modifiques salvo que se pida explícitamente.

## Entregables y fecha

- **Fecha límite: miércoles 9 de diciembre de 2026.**
- Se entrega: reporte en PDF, código fuente completo, modelo entrenado, repositorio en GitHub y
  dataset publicado en Mendeley Data.
- Los archivos de entrega se nombran `26b_IASC_PF_<NombreCompleto>.pdf` y
  `26b_IASC_PF_<NombreCompleto>.py`.
- Hay que **aplicar Y ANALIZAR** cuatro técnicas: **Dropout**, **Batch Normalization**, **aumento
  de datos** y **aprendizaje transferido**. No basta con usarlas: el reporte explica su efecto.

## Reparto por carpeta

| Persona | Carpetas |
|---|---|
| Julián | `panel/`, `app-movil/`, `servicio-ia/` |
| Maryjose | `modelo/` (dataset, entrenamiento, pesos y métricas) |

Nadie toca la carpeta del otro sin avisar. Si una tarea necesita cambiar la carpeta del otro
(p. ej. ajustar `servicio-ia/` porque el modelo cambió), se avisa primero y va en su propio PR.

## Decisiones de arquitectura ya tomadas

No se vuelven a discutir salvo que el usuario lo pida.

- **El modelo corre en un servicio de Python aparte** (`servicio-ia/`), no dentro del panel. **No
  se exporta a ONNX:** se queda como `.pt` y se carga con ultralytics.
- **La app Flutter nunca habla con el servicio de Python:** todo pasa por la Web API de .NET.
- **Flutter compila solo para Android;** no se configura iOS por no tener Mac.
- **Voceo en el panel con `speechSynthesis` del navegador.** El parlante se empareja por Bluetooth
  a nivel del sistema operativo: no se programa nada de Bluetooth. (La app móvil usa `flutter_tts`.)
- **Qué prendas exige cada área vive en la tabla `RequisitosArea`**, no fijo en el código.
  Cocina exige las tres; Servicio a mesas exige cubrebocas y mandil (así lo siembra
  `SembradorDatos`, que solo actúa con la base vacía).
- **Modelo base: YOLOv8n.** YOLO12m se usa solo como corrida de comparación.
- **Partición del dataset: 80/20 POR PERSONA**, con dos personas apartadas solo para validación
  (la misma persona nunca queda en entrenamiento y validación a la vez).
- **Entrenamiento:** semilla fija 42, paro anticipado con paciencia 40; se guardan `best.pt` y
  `last.pt`.

## Servicio IA (`servicio-ia/`)

- Python **3.13**, FastAPI, ultralytics. Entorno virtual en `servicio-ia/.venv` (no va en git);
  `requirements.txt` con versiones fijas. Arranque: `uvicorn app.main:app --port 8000`.
- **Dos modos** con `MODO_SIMULADO` (en `.env`): `true` inventa detecciones coherentes sin modelo;
  `false` carga `RUTA_MODELO` (`modelos/best.pt`). Los dos detectores tienen la misma interfaz
  (`detectar_cuadros` → mejor caja por prenda y cuadro) y pasan por la misma `rafaga.combinar`.
- **El contrato con el panel es el JSON de `POST /detectar`** (ver `servicio-ia/README.md`):
  no cambies su forma sin avisar, porque el panel depende de ella.
- `obligatorias` (opcional, campo repetido) son las prendas que exige el área: solo cambian la
  franja de la imagen anotada, para que la evidencia diga lo mismo que el registro del panel.
- **Ráfaga:** una prenda queda detectada si se vio (confianza ≥ umbral) en MÁS de la mitad de los
  cuadros; la confianza es el promedio de esos cuadros.
- **Umbral 0.6 por defecto** (antes 0.5; sale de `modelo/tabla_umbrales.py`) **y conviene alto:**
  un falso «sí trae cubrebocas» es mucho peor que mandar a reintentar.
- El modelo real valida que sus clases sean exactamente `gorra`, `cubrebocas`, `mandil`; si no,
  `/salud` da el error y `/detectar` responde 503.
- **`POST /encuadre`** (`app/encuadre.py`): dice si la persona está bien colocada, con `yolov8n-pose` ya
  entrenado (`modelos/yolov8n-pose.pt`, no va a git). No toca `best.pt` ni `/detectar`. Es una ayuda: si el
  modelo de pose falta, todo lo demás funciona. Se calienta al arrancar (la primera imagen tarda segundos).
- Pruebas: `pytest` desde `servicio-ia/`. Las del modo real fabrican un `.pt` con pesos al azar.

## Contrato del servicio de IA

`POST /detectar` (multipart: `imagenes` repetido, `umbral` y `obligatorias` opcionales) responde
exactamente esto (`app/esquemas.py`, `RespuestaDeteccion`):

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

- `detecciones` trae **siempre las tres prendas, en ese orden** (gorra, cubrebocas, mandil).
- `caja` es `[x1, y1, x2, y2]` en píxeles de la imagen anotada; `null` si no se detectó.
- `imagen_anotada_base64` es un JPEG: la evidencia que guarda el panel.
- Errores: 400 (archivo que no es imagen, demasiadas o prenda desconocida en `obligatorias`),
  422 (falta `imagenes` o umbral fuera de rango), 503 (modelo no cargado).
- **Si el modelo produce otra cosa** (otras clases, otro formato de salida, otra versión de
  ultralytics), **se ajusta en el servicio y NUNCA en el panel.** El panel solo conoce este JSON.

## Modelo (`modelo/`)

Carpeta de **Maryjose** (dataset, entrenamiento, pesos y métricas). Lo marcado como
**Pendiente** es lo que falta y quién lo hace.

**Ya decidido** (ver «Decisiones de arquitectura» y «Entregables»):

- Clases exactamente `gorra`, `cubrebocas`, `mandil`, en minúsculas. Ese mismo orden en
  `data.yaml` (`names`) para que todo coincida.
- YOLOv8n como base, partiendo de los pesos preentrenados (`yolov8n.pt`): eso es el aprendizaje
  transferido. YOLO12m solo como corrida de comparación.
- Partición 80/20 **por persona** (todas las fotos de una persona caen del mismo lado), con dos
  personas apartadas solo para validación. Semilla 42, paciencia 40, se guardan `best.pt` y `last.pt`.
- El script de entrega es `26b_IASC_PF_<NombreCompleto>.py`.
- El dataset va en `modelo/dataset/` (ignorado por git) y se publica en Mendeley Data; los pesos,
  como Release de GitHub. Nada de eso se sube al repositorio.

**Compatibilidad con el servicio** (para que `best.pt` funcione a la primera):

- El servicio usa **ultralytics 8.4.221** (`servicio-ia/requirements.txt`). Entrenar con esa misma
  versión o avisar si se usa otra.
- Para probar unos pesos: copiarlos a `servicio-ia/modelos/best.pt`, poner `MODO_SIMULADO=false`
  en `servicio-ia/.env`, arrancar el servicio y revisar `GET /salud` (`"modelo_cargado": true`,
  `"error": null`). Si las clases no coinciden, ahí lo dice.

**Resuelto por Maryjose (PR #7, 2026-12-05).** Detalle en `modelo/GUIA_ENTRENAMIENTO.md`:

- **Dataset:** 610 fotos de 7 personas, etiquetadas en Roboflow (formato YOLOv8). Solo se etiqueta la
  prenda **bien puesta**: cubrebocas en la barbilla o gorra en la mano no llevan caja.
- **Validación: p02 y p04** (158 fotos, 26 %); entrenamiento: las otras cinco (452). Con personas
  completas no sale 80/20 exacto.
- **Scripts:** `renombrar_fotos.py` → Roboflow → `armar_particion.py` → el script de entrega
  `26b_IASC_PF_MaryjoseQuinonesHernandez.py` (corridas) → `tabla_umbrales.py` y `graficas.py`. Los
  comandos están en `INSTALACION.md`, sección 10. Los resultados quedan en `modelo/resultados/`
  (ignorado por git).
- **Métrica principal: mAP50-95 en validación.** Modelo final: `base` (YOLOv8n preentrenado, 0.799).
- **Dropout:** el parámetro de ultralytics no hace nada en detección (se demostró con una corrida); se
  aplicó de verdad en la cabeza. **Batch Normalization:** se comparó con y sin sus capas, con tasa de
  aprendizaje baja, porque sin ellas la configuración normal diverge.
- **Umbral recomendado para el servicio: 0.6.** Se eligió con las mismas fotos de validación, así que
  «0 errores» es optimista: hay que decirlo en el reporte y probarlo con la cámara real.

**Pendiente:**

- [x] Maryjose: Release `v1.0` publicado con `best.pt` (SHA-256
  `4cf24ff2b00f20d0e72ca58714b0be80f8b9c9c4e647edc37049b08ae05fb9a4`) y sus métricas.
- [x] Dataset en Mendeley Data, DOI `10.17632/jxyfx9rxwm.1` (https://doi.org/10.17632/jxyfx9rxwm.1). Lo subió
  Julián el 2026-12-08 con el paquete que armó Maryjose (`modelo/dataset/mendeley/`). Se pulsó Publish el 2026-12-09;
  Mendeley lo revisa antes de activar el DOI.
- [x] Julián: `best.pt` instalado en su PC con `MODO_SIMULADO=false` y `VERSION_MODELO=v1.0`. `/salud`
  sin error y `/detectar` con la forma del contrato (~0.3 s por ráfaga de 5 cuadros en CPU). Solo se
  probó con imágenes SIN las prendas: falta ver que las detecte.
- [x] Julián: pruebas con la cámara real en la marisquería y en casa (2026-12-07, ver la bitácora). El
  umbral se queda en 0.6: subirlo no separa los falsos (llegaron a 0.91) de las gorras reales.

## Reglas

- **Clases del modelo:** exactamente `gorra`, `cubrebocas`, `mandil`. Ni más ni menos, con esos
  nombres, en minúsculas.
- **Idioma:** código y comentarios en español. **Sin acentos ni ñ en nombres** de variables,
  funciones, clases, archivos, tablas y columnas (p. ej. `numero_empleado`, `NumeroEmpleado`).
  Los textos que ve el usuario sí llevan acentos.
- **Base de datos:** nombres de tablas y columnas en español.
- **Sin autenticación:** NO se usa BELAUTH ni ningún sistema de autenticación del hospital.
- **Identificación:** solo por número de empleado, sin contraseña.
- **Es un proyecto escolar:** prioriza claridad sobre sofisticación. Código simple y legible,
  pocas capas, pocas dependencias, nada de patrones que no hagan falta.
- **No subir a git** los pesos del modelo (`*.pt`), las imágenes del dataset ni las capturas de
  evidencia (ya están en `.gitignore`).

## Base de datos

- **Siempre local:** SQL Server `.\SQLEXPRESS`, base `PanelHigiene`, autenticación de Windows.
  No hay servidor remoto ni nube.
- La cadena de conexión va en `panel/PanelHigiene/appsettings.Development.json` (no va en git; la
  plantilla es `appsettings.Development.ejemplo.json`). `appsettings.json` no lleva credenciales.
- **Migraciones de EF Core** (code first) en `panel/PanelHigiene/Datos/Migraciones`. Nada de base de
  datos primero.
- EF Core 10.0.x: la 11 pide .NET 11, que no está instalado.

## Panel: htmx

- **htmx 2.0.11** servido desde `panel/PanelHigiene/wwwroot/lib/htmx/htmx.min.js` y referenciado en
  `Pages/Shared/_Layout.cshtml`. **Nunca desde un CDN**: la demostración puede ser en un salón sin
  internet y el panel se rompería entero. Lo mismo para cualquier otra librería de JS o CSS: se
  descarga a `wwwroot/lib/` y se sirve desde ahí.
- **Convención en todas las pantallas:**
  - Lo que se actualiza solo vive en una **vista parcial** `_Algo.cshtml`, junto a su página.
  - La página completa pinta esa misma parcial por dentro (`<partial name="_Algo" ... />`), así el
    HTML es igual venga por htmx o no.
  - El `PageModel` hereda de `PaginaHtmx` (`Htmx/PaginaHtmx.cs`):
    - En un GET: `return ParcialOPagina("_Algo", modelo);`, que devuelve la parcial si la petición
      es de htmx y la página completa si no.
    - En un POST: `if (EsHtmx) return Partial("_Algo", modelo);` y si no,
      `return RedirectToPage(...)` (POST → redirección → GET).
  - La petición de htmx se detecta **por el encabezado `HX-Request: true`** (`Request.EsHtmx()`),
    salvo `HX-History-Restore-Request: true`, que pide la página completa (botón Atrás).
  - **Todo debe funcionar con JavaScript deshabilitado:** cada elemento con `hx-get`/`hx-post` es
    también un `<form>` con `method` y `action` (o un enlace con `href`) que hace lo mismo sin htmx.
  - Los formularios POST llevan el token antiforgery (`asp-antiforgery="true"` si se escribe
    `action` a mano); htmx lo envía con los demás campos del formulario.
- **Ejemplo de referencia:** `Pages/Empleados/` (buscador que se actualiza al escribir y botón
  Activar/Desactivar por renglón). Copiar de ahí al hacer una pantalla nueva.
- **Excepción: la pantalla de Estación.** Ahí **NO se usa htmx para el flujo de captura**, porque hay
  cámara, ráfaga de cuadros y síntesis de voz, que requieren JavaScript. htmx ahí se limita, si
  acaso, a mostrar el resultado final.

## Panel: estilos y vistas

- **NO se usa nada de los kits del hospital** (BELDesign, kit BEL / BELDS, su CSS, JS, tokens,
  sprite ni logotipo). Son software propietario del Sanatorio Español: su licencia prohíbe usarlos
  fuera de él sin autorización por escrito. Tampoco nada de BELAUTH.
- **Base: Bootstrap 5.3.3** (MIT), local en `wwwroot/lib/bootstrap`. Usar sus clases antes de
  escribir CSS propio.
- **Fuentes e iconos libres**, locales y con su licencia junto a los archivos (detalle y cómo
  agregar un icono en `wwwroot/lib/LEEME.md`):
  - Mulish (interfaz) y JetBrains Mono (números), SIL OFL, en `wwwroot/lib/fuentes`.
  - Iconos Lucide (ISC) en el sprite `wwwroot/lib/lucide/iconos.svg`, solo los que se usan.
    En una vista: `@Html.Icono("camera")` (`Vistas/Iconos.cs`).
- **CSS propio** solo en `wwwroot/css/site.css`, para lo que Bootstrap no trae. Colores en
  variables de `:root` (`--color-marca`, `--color-cumple`, `--color-falta`).
- **Todo el panel usa el ancho completo de la pantalla** (decisión del usuario): `<main>` y el pie
  llevan la clase `contenido` (margen lateral que crece con la pantalla), no `container-xl`. No
  centrar ni limitar el ancho de una pantalla nueva. Excepción: la Estación, cuyo contenido va
  centrado para leerse a un metro.
- **Menú:** las secciones (Estación, Registros, Tableros, Empleados, Áreas) salen de
  `Vistas/Secciones.cs`. Una sección nueva se agrega ahí y aparece en el menú y en el inicio.
- Sección sin construir: `<partial name="_MarcadorPosicion" model="@("lo que tendrá")" />`.
- **Estación** (`Pages/Estacion`): la página pone `ViewData["ClaseCuerpo"] = "modo-estacion"`.
  - La lee alguien **parado a un metro**: letra muy grande (título ~58 px, texto ~33 px y número
    ~90 px en una tablet de 800×1280), pocos elementos y botones de al menos 5rem de alto.
  - En **vertical** todo va apilado y debe caber sin desplazarse en 800×1280.
  - En horizontal (laptop) va en dos columnas: cámara a la izquierda, captura a la derecha.
- Textos de la interfaz en español, de **usted**, con acentos.

## Panel: Estación (flujo de verificación)

- Archivos: `Pages/Estacion/Index.cshtml(.cs)`, `wwwroot/js/estacion.js`, `Servicios/`.
- **Flujo:** número con teclado en pantalla → `GET ?handler=Empleado&numero=` → cámara con guía de
  la cadera para arriba → **espera a que esté dentro de la silueta** → cuenta regresiva de 3 s → ráfaga de 5 cuadros en 2 s (recortados a 3:4,
  igual que la vista previa) → `POST ?handler=Verificar` → resultado a pantalla completa y voz →
  a los 5 s, de vuelta al inicio.
- **Encuadre:** un cuadro chico cada ~¼ s a `POST ?handler=Encuadre` (el panel pregunta a `/encuadre`).
  Tres «listo» seguidos → silueta verde y cuenta; si se sale durante la cuenta, vuelve a esperar. Dice qué
  corregir en pantalla y en voz (máximo cada 5 s). A los 60 s sin lograrlo, avisa y apaga la cámara. Si el
  encuadre no responde 3 veces, sigue sin revisar la posición. Se apaga con `Estacion:ExigirEncuadre` en
  `appsettings.json`. La app móvil todavía no lo usa.
- **El navegador NO llama al servicio de Python.** Manda los cuadros al panel; el panel llama a
  `POST /detectar` (`ServicioDeteccion`), cruza con `RequisitosArea` (`EvaluadorCumplimiento`, solo
  las prendas **obligatorias** del área) y guarda. Así nadie puede registrar un «cumplió» falso.
- El panel le manda al servicio las prendas obligatorias del área (campo `obligatorias`) para que
  la franja de la imagen anotada diga lo mismo que el registro.
- **Si el servicio no responde, responde con error o con algo incompleto: 503 y NO se guarda
  nada** (ni registro ni foto). Nunca se registra un cumplimiento sin verificarlo.
- Se guarda la **imagen ANOTADA** que devuelve el servicio, en la carpeta `evidencias/` del panel
  (`Estacion:CarpetaEvidencias`, fuera de `wwwroot`, no va a git), con la ruta relativa en
  `Verificaciones.RutaImagenAnotada`. Si falla la base, se borra la foto.
- También se guardan `VersionModelo`, `UmbralUsado` y `CuadrosEvaluados` (del servicio) y el
  `Dispositivo`. Este último sale de `?dispositivo=Tablet cocina`, que se recuerda en el navegador,
  o de `Estacion:Dispositivo` en `appsettings.json`.
- **URL del servicio** en `appsettings.json` → `ServicioIa:Url` (por omisión `http://localhost:8000`).
- **Voz:** `speechSynthesis` en es-MX. La primera frase (muda) se dice dentro del gesto de
  Confirmar, para que el navegador permita las siguientes. Mensajes: «Nombre, equipo completo, puede
  pasar» / «Nombre, falta gorra y cubrebocas».
- **Cámara:** solo funciona en `localhost` o con `https`. Si la tablet abre el panel desde otra
  computadora por `http://IP`, el navegador la bloquea.

## Panel: Registros

- Archivos: `Pages/Registros/` (`Index` + `_TablaRegistros`, `Detalle` + `_Detalle`,
  `FiltroRegistros.cs`) y `wwwroot/js/registros.js`.
- Lo más reciente primero (`FechaHora` desc, `Id` desc), **20 por página, paginado en el servidor**.
- **Filtros en la URL** (`desde`, `hasta`, `empleado`, `area`, `resultado` = `cumple`/`no-cumple`,
  `pagina`); `FiltroRegistros` los aplica igual a la tabla y al CSV. Fechas al revés se acomodan;
  `hasta` incluye todo ese día.
- **«Qué faltó»** = detalles con `Obligatoria` y no `Detectado`. `Obligatoria` se guarda en cada
  detalle al verificar (lo que exigía el área EN ESE MOMENTO); **no se recalcula** con los
  requisitos actuales, para que el registro no cambie después.
- **Detalle:** con htmx abre en un `<dialog>`; sin JavaScript es la página `/Registros/Detalle/{id}`.
  La imagen sale por `?handler=Imagen` (vive fuera de `wwwroot`); `AlmacenEvidencias.RutaCompleta`
  impide salir de la carpeta de evidencias.
- **CSV** (`?handler=Csv` + filtros): todo lo filtrado, sin paginar, UTF-8 con BOM (Excel). Las
  celdas que empiezan con `= + - @` llevan `'` delante para que Excel no las tome como fórmula.
- Aviso de privacidad al pie: las imágenes son evidencia de cumplimiento, sin reconocimiento facial.

## Panel: Tableros

- Archivos: `Pages/Tableros/` (`Index`, `_Tableros`, `_GraficaLinea`, `_GraficaColumnas`,
  `_GraficaRanking`, `_TablaDatos`), `Vistas/Graficas.cs` (geometría) y `wwwroot/js/tableros.js`
  (tooltip).
- **Gráficas en SVG hechas en Razor, sin librerías.** Una serie por gráfica = un solo color,
  `--color-dato` (#0b7fa8, validado: luminosidad, saturación y contraste ≥ 3:1; el azul del panel
  no pasa la saturación para marcar datos). Los textos usan colores de texto, nunca el del dato.
- Trazo: línea de 2px, puntos de 8px con anillo blanco, columnas de máximo 24px con punta
  redondeada y base cuadrada, cuadrícula de 1px sólida. Solo se rotula lo que importa (último
  valor, máximo y mínimo); el resto, en el tooltip y en «Ver datos en tabla» (cada gráfica tiene
  la suya). Tooltip con ratón y con teclado; zona de hover más grande que la marca.
- **Filtro:** rango de fechas (por omisión los últimos 30 días; atajos Hoy/7/30/90) y área. Todo
  respeta el filtro. Los filtros van DENTRO de la parcial (un atajo cambia las fechas de los
  campos). Fechas al revés se acomodan; máximo un año.
- Sumas en SQL (`GROUP BY` por día, área, hora y prenda), no en memoria.
- Días u horas sin datos quedan en blanco (no es lo mismo que 0 %).
- **«Qué prenda falta más»** cuenta detalles `Obligatoria` y no `Detectado`; el % es sobre los
  incumplimientos (puede sumar más de 100 %). El hallazgo («conviene revisar el abasto») solo sale
  si una prenda domina con ≥ 60 % y sin empate.
- **Tarjetas:** son de hoy si hoy está en el rango; si no, del último día del rango. **No hay
  turnos**: «empleados que no han pasado el chequeo» = empleados activos (del área) sin una
  verificación que cumpla ese día (sin verificarse + no han cumplido).
- Con un área filtrada, «por área» muestra el número en vez de una gráfica de una sola columna.
- **Por empleado** (`_Empleados.cshtml`, a todo lo ancho): tabla con barra de cumplimiento,
  verificaciones, días con incidencia (día con al menos una verificación que no cumplió; su tooltip
  lista las fechas) y una tira con un cuadro por día (rojo `--color-falta` = incidencia, azul
  `--color-dato` = cumplió, vacío = no se verificó; pareja validada para daltonismo). Del menor al
  mayor cumplimiento; los que no se verificaron, al final. La tira solo en periodos de hasta 62 días.
  Suma en SQL por empleado y día.
- Las gráficas van **dos por renglón** aunque sobre ancho: con cuatro, la letra de los ejes queda
  de ~8px y no se lee.
- Dentro de `@for`/`@if`, Razor toma `<text>` como etiqueta suya: las `<text>` de SVG van con `@:`.

## Panel: Empleados y Áreas (catálogos)

- **Empleados** (`Pages/Empleados/`): lista con búsqueda y filtro de estado (htmx), alta y edición
  en una sola página `Editar/{id?}` (sin JavaScript, POST → redirección, aviso con TempData en
  `_Aviso`), y **baja lógica** («Dar de baja» / «Reactivar» = campo `Activo`). **Nunca se borra un
  empleado**: sus verificaciones lo necesitan. Un empleado dado de baja no puede verificarse.
- **Supervisor** (`Empleados.EsSupervisor`, casilla en alta/edición): quien lo tiene ve en la app
  Supervisión, Registros, Estadísticas y Verificar; los demás, solo Mi historial. Es una casilla de un
  empleado y no una cuenta admin aparte (una cuenta que no es persona saldría siempre «sin verificar»).
  **No es seguridad:** no hay contraseña y la API no comprueba quién llama; decirlo en el reporte.
- Validaciones: número solo dígitos (hasta 10) y **único** (se revisa antes de guardar y, si dos
  guardan a la vez, lo detiene el índice único); nombre, puesto y área obligatorios; solo áreas
  activas (o la que ya tenía).
- **Áreas** (`Pages/Areas/`): lista con las tres prendas como casillas grandes que **se guardan al
  marcarlas** (htmx reemplaza el renglón; sin JavaScript, botón Guardar en `<noscript>`). Alta y
  edición (nombre, activa, prendas) en `Editar/{id?}`.
- Reglas de área (en `Area.FijarRequisitos`, una sola vez para las dos pantallas): siempre tres
  renglones en `RequisitosArea` y **al menos una prenda obligatoria**. Nombre único (sin distinguir
  mayúsculas). No se desactiva un área con empleados activos.
- Cambiar los requisitos solo afecta verificaciones nuevas (las viejas guardaron `Obligatoria`).
- Mensajes que aparecen tras un cambio (guardado / error) van **debajo** de los controles y con su
  espacio reservado: si empujaran los controles, el siguiente clic caería en otro (igual que en el
  teclado de la Estación).
- En los formularios, un campo vacío llega como `null`: normalizar con `?.Trim() ?? ""`.

## Panel: Web API para la app (`panel/PanelHigiene/Api/`)

- **La app Flutter NUNCA habla con el servicio de Python: todo pasa por esta API.**
- Controladores `[ApiController]` en `Api/` (`EmpleadosController`, `VerificacionesController`,
  `SupervisionController`, `TablerosController`, `AreasController`), contratos en `Api/Contratos.cs`, mapeo a mano en
  `Api/Mapeo.cs`. Sin autenticación (proyecto escolar; identificación solo por número de empleado).
- **Swagger** en `/swagger` (Swashbuckle.AspNetCore.SwaggerUI, sin CDN) sobre `/openapi/v1.json`
  (Microsoft.AspNetCore.OpenApi). Los comentarios `///` de controladores y contratos SON la
  documentación: escríbalos en español y para quien programa la app.
- **No duplicar lógica con las páginas:** la verificación es `ServicioVerificacion` (Estación y
  `POST /api/verificaciones`) y los indicadores son `IndicadoresTableros` (pantalla Tableros,
  `GET /api/tableros/resumen` y `GET /api/supervision/turno-actual`). Así dan los mismos números.
- Errores como ProblemDetails con el mensaje en español en `detail`. Códigos del POST: 201 (con
  `Location`), 400 (datos o imágenes no válidas), 404 (no existe el número), 409 (dado de baja),
  503 (servicio de detección caído). **En 400 y 503 no se guarda nada.**
- JSON en camelCase; enums como texto camelCase (`paso`, `noHaCumplido`, `sinVerificar`); prendas en
  minúscula; fechas y horas locales sin zona. Formulario del POST: `numeroEmpleado`, `dispositivo`
  (por omisión «App móvil») e `imagenes` (de 1 a 10).
- **Racha** (`Servicios/Racha.cs`, decisión del usuario 2026-11-29): días seguidos en que su
  **ÚLTIMA** verificación del día cumplió (si le faltó algo a media jornada y lo corrigió, el día
  cuenta). Hoy no la corta aunque su última haya fallado: todavía puede corregirlo. Los días sin
  verificar no la cortan ni la suman (no hay turnos). Es distinto de «días con incidencia» de
  Tableros (cualquier fallo cuenta): la racha motiva, Tableros supervisa.
- **«Turno actual»**: no hay turnos en el sistema; son todos los empleados activos durante el día
  de hoy (la respuesta lo dice en `nota`).
- La imagen anotada de una verificación: `GET /api/verificaciones/{id}/imagen`.
- **Registros de todos:** `GET /api/verificaciones` con los filtros de la pantalla de Registros (usa el
  mismo `FiltroRegistros`). `GET /api/areas` es para los filtros de la app.

## App móvil (`app-movil/`, Flutter, solo Android)

- Proyecto `higiene_movil`, applicationId `io.github.julianvaldess.higiene_movil`. **No configurar
  iOS** (no existe la carpeta `ios/`).
- **Solo habla con la API del panel**, nunca con el servicio de Python.
- Pocas dependencias: `http`, `shared_preferences`, `flutter_localizations`, `camera` (oficiales) y
  `flutter_tts` (MIT, la pidió el usuario). Estado
  simple: `Sesion` es un `ChangeNotifier` y `main.dart` escucha con `ListenableBuilder` (sin
  Riverpod ni otros paquetes de estado). Material 3 con el color del panel (`0xFF0B5D7A`), en es-MX.
- **URL de la API en `assets/config.json`** (`urlApi`, `segundosEspera`), no en el código.
  `10.0.2.2` = el `localhost` de la PC visto desde el emulador. Teléfono real: IP de la PC y panel
  con `--urls http://0.0.0.0:5122`. El manifiesto permite `http` (usesCleartextTraffic) y pide INTERNET.
- **Todo error de red pasa por `ErrorApi`** (`sinConexion`, `noEncontrado`, `servidor`, `solicitud`)
  con un mensaje listo para mostrarse; las pantallas no tratan excepciones de `http` directamente.
- Sesión: el empleado (JSON) se guarda en `shared_preferences` con la clave `sesion.empleado`. Al
  abrir entra directo con lo guardado (aunque no haya red) y revisa en segundo plano con la API; si
  lo dieron de baja o ya no existe, cierra la sesión con aviso.
- Pruebas en `test/` con una API falsa (`MockClient` de `package:http/testing.dart`, en `apoyo.dart`).
  `flutter analyze` sin avisos y `flutter test` en verde antes de cada commit.
- Emulador disponible en esta PC: `Medium_Phone_API_37.0` (se arranca con
  `%LOCALAPPDATA%\Android\Sdk\emulator\emulator.exe -avd Medium_Phone_API_37.0`; `flutter emulators
  --launch` no lo arrancó). **Viene en UTC**: ponerle la zona de la PC con
  `adb shell cmd alarm set-timezone America/Mexico_City`, o «Hoy/Ayer» no cuadran con el panel (la API
  manda horas locales sin zona). La cámara del emulador es una escena virtual. Para probar Verificar,
  dar el permiso con `adb shell pm grant io.github.julianvaldess.higiene_movil android.permission.CAMERA`.
- Tras compilar, `cd android && ./gradlew --stop`: los procesos de Gradle ocupan ~2 GB y la PC ya se
  quedó sin memoria una vez con panel + servicio + emulador.
- **Mi historial = seguimiento personal, no vigilancia**: la racha va primero y en grande; un día sin
  cumplir se dice «todavía puede cumplir hoy» en color de aviso (tertiary), nunca en rojo de error.
- **Secciones según el usuario** (`inicio_pantalla.dart`): el supervisor tiene cinco (Supervisión,
  Registros, Estadísticas, Verificar y Mi historial); los demás solo ven Mi historial, sin barra inferior.
- **Recarga:** cada sección se carga al entrar a ella y al volver a la app (mixin `RecargaAlEntrar`).
- **Supervisión**: lo de hoy. Primero quienes se verificaron y no cumplieron, luego los sin verificar.
- **Registros**: todos los empleados, con foto en chico, búsqueda y filtros (fecha, resultado y área). Al
  tocar uno se abre el mismo detalle de Mi historial, con la persona arriba.
- **Estadísticas**: los Tableros del panel (misma API, mismos números). Gráficas con `CustomPainter`, sin
  librerías (`grafica_porcentaje.dart`), con el color `#0b7fa8` del panel, lectura al tocar y tabla de
  datos. No trae la tira día por día de cada empleado, que no cabe en el teléfono.
- **Verificar**: la cámara solo se enciende con la pestaña a la vista y se suelta al salir de ella o de
  la app (`activa` + `WidgetsBindingObserver`). Ráfaga de 5 fotos con `takePicture` repartidas en ~2 s
  (si la cámara es lenta tarda más); las fotos temporales se borran. Dispositivo: «App móvil · revisó
  <número de quien usa la app>». Si se corta la conexión A MEDIO ENVÍO, la verificación pudo guardarse
  (pasó en pruebas): la app lo dice y pide revisar Supervisión antes de repetir.
- **Voz** (`lib/voz.dart`, pedido de Julián 2026-12-08: que no haya que instalar nada): con una voz en
  español **instalada** en el teléfono usa `flutter_tts` y dice el nombre; si no, suena una grabación de
  `assets/voz/` (9 `.wav`, sin nombre) con `MediaPlayer` por el canal `higiene/voz` de `MainActivity.kt`.
  Las genera `recursos/voz/generar_voces.ps1` con la voz es-MX de Windows. El manifiesto declara
  `TTS_SERVICE` en `<queries>`: lo pide `flutter_tts` desde Android 11 para ver el motor de voz.

## Logo e instalación

- Logo de la marisquería en `recursos/logo/Logo_Marisqueria.jpeg`. `recursos/logo/generar_recursos.py`
  (Pillow, con el venv de servicio-ia) genera favicon, logo del menú y **fondo del panel** (contorno en
  blanco y negro, `img/fondo-contorno.png`, al 7 % de opacidad en `body::before`), y en la app el ícono
  (clásico y adaptativo) y el splash (`launch_background.xml` y, para Android 12+, `values-v31`).
- **Splash** (decisión del usuario 2026-11-29): fondo **negro** con la **foto original** (que ya trae
  fondo negro) y dura **3 s contados desde que Android abre la app**. El nativo cubre la carga y
  `SplashPantalla` (Flutter, `assets/splash/logo_splash.jpg`, 168 dp, medido para que coincida con el
  nativo de Android 12+) completa el tiempo; `MainActivity.kt` le da a Dart los ms desde el inicio del
  proceso por el canal `higiene/arranque`. Medido en release: se quita a los ~3.1 s. Las pruebas
  pasan `splash: Duration.zero` (es el valor por omisión de `HigieneApp`).
  Si cambia el logo, se reemplaza el .jpeg y se vuelve a correr el script.
- **`INSTALACION.md`** es la guía para una PC nueva sin nada instalado. **Regla del usuario: se
  actualiza en el mismo commit** de cualquier cambio que agregue un programa, versión, paso,
  configuración, puerto o variable.

## Qué no va a git

| Qué | Dónde se publica |
|---|---|
| Pesos del modelo (`*.pt`) | Release de GitHub |
| Dataset (imágenes y etiquetas) | Mendeley Data |
| Capturas de evidencia (`evidencias/` del panel) | Se quedan locales; no se publican |

Ya están en `.gitignore`.

## Git

- Repositorio privado: `JulianValdess/ModeloMarisqueria` (GitHub personal, no la cuenta de trabajo).
- **No trabajes en `main`.** Antes de cambiar código, crea una rama con el prefijo de la carpeta:
  `modelo/`, `panel/`, `ia/` (servicio-ia), `movil/` (app-movil) o `docs/`, seguido de un tema
  corto en minúsculas con guiones (p. ej. `panel/registro-empleado`).
- Ramas cortas; se integran a `main` con un Pull Request.
- Un PR que toque algo compartido (README, `data.yaml`, el formato de respuesta del servicio-ia,
  las clases del modelo) lo revisa la otra persona.
- Haz commit o push solo cuando se pida.
- **Sin coautoría de Claude:** los mensajes de commit y de PR NO llevan `Co-Authored-By: Claude`
  ni la línea «Generated with Claude Code». El autor es solo quien hace el commit.
- Los pesos se publican como Release de GitHub y el dataset en Mendeley Data (enlaces en el README).
- Flujo para compartir (README, «Lista para cuando termine sus cambios»): se clona una vez y luego
  `git pull` de `main`; cada quien integra su rama a `main` por PR después de `git merge main` en su
  rama. El enlace de Mendeley ya está en el README.

## Estado

- Estructura de carpetas, `.gitignore`, `README.md` y este archivo creados.
- Panel: proyecto `panel/PanelHigiene` (Razor Pages, .NET 10) con entidades, `ContextoHigiene` y
  sembrador. Las cinco secciones funcionan: Estación (cámara, ráfaga, servicio, voz y registro),
  Registros (filtros, paginación, CSV y detalle), Tableros (tarjetas, 4 gráficas y por empleado),
  Empleados (alta, edición y baja lógica) y Áreas (alta, edición y prendas obligatorias).
- Web API para la app con Swagger (`/swagger`).
- App móvil: acceso por número (recordado); Mi historial (racha, hoy, verificaciones con su imagen) y,
  para el supervisor, Supervisión (pendientes de hoy y por área), Registros (todos, con foto),
  Estadísticas (los Tableros) y Verificar (cámara, ráfaga, envío, resultado y voz).
- Maryjose (usuario de GitHub **Mxryz**) ya está invitada como colaboradora; trabaja `modelo/`.

## Bitácora (qué se ha hecho)

Para que quien clone el repositorio sepa cómo se llegó aquí. Detalle en `git log` y en los Pull
Requests de GitHub.

- **2026-11-29:** estructura del proyecto, convención de ramas y `.gitignore` (pesos y dataset
  fuera de git). Panel completo (Estación, Registros, Tableros, Empleados, Áreas y Web API con
  Swagger) y app móvil (acceso, Mi historial, Supervisión y Verificar) en el PR #1. Servicio de
  detección con modo simulado y modo real en los PR #2 y #3. Maryjose invitada como colaboradora.
- **2026-12-02:** se pasaron a este archivo las decisiones tomadas en las conversaciones de
  claude.ai: entregables y fecha, reparto por carpeta, decisiones de arquitectura, contrato de
  `POST /detectar` y qué no va a git (PR #4). Servicio a mesas pasó a exigir **gorra y
  cubrebocas** (antes gorra y mandil), en el código y en la base local de Julián. Se agregó la
  sección del modelo con lo decidido y lo pendiente de Maryjose (PR #5). Se aclaró cómo saber
  con quién se trabaja (`git config user.name`) y se agregó esta bitácora.
- **2026-12-05:** Maryjose terminó el dataset, las 10 corridas y el análisis de las técnicas (PR #7).
- **2026-12-06:** Julián revisó y fusionó el PR #7 a `main`. En dos PR aparte: el umbral del servicio
  pasa de 0.5 a 0.6 (rama `ia/umbral-06`), y `modelo/resultados/` entra a `.gitignore`, se corrige el
  comando de `renombrar_fotos.py` en `INSTALACION.md` y se actualiza esta documentación (rama
  `docs/ajustes-modelo`). Maryjose publicó el Release `v1.0` y corrigió los números de su guía. Se
  fusionaron los PR #8, #9 y #10, y el servicio de Julián ya corre con el modelo real.
- **2026-12-07:** primeras pruebas con el modelo `v1.0` (Estación y Galaxy A32). Sin prendas, bien; un
  casco no lo tomó como gorra. **Un cubrebocas azul no lo detectó en 6 de 6** (confianza ~0): el dataset
  solo tiene cubrebocas **negro**. También hubo un falso mandil con chamarra (0.64). Decisión de Julián:
  no reentrenar por ahora, probar con las mismas prendas del dataset y documentar la limitación. Se agregó
  el encuadre a la Estación (rama `ia/encuadre-estacion`).
- **2026-12-07 (tarde y noche):** 25 verificaciones con el modelo `v1.0` (folios 192 a 216), 20 en la
  marisquería y 5 en casa, comparando cada foto a ojo (en el 197 y el 204 se contó gorra al revés):

  | Prenda | La traía y la detectó | No la traía y dijo que sí |
  |---|---|---|
  | Cubrebocas (negro) | 18 de 19 | 0 de 6 |
  | Mandil | 12 de 14 | 1 de 11 |
  | Gorra | 14 de 14 | 6 de 11 |

  Los 6 falsos de gorra fueron cabello oscuro con una pantalla encendida detrás; no se probó lo suficiente
  sin ella para saber si es la causa. El mandil negro no se vio sobre ropa negra en 2 casos y una playera
  negra se tomó por mandil en 1. Hubo **dos «equipo completo» falsos** en Cocina: 198 (gorra) y 213 (mandil).
- **2026-12-08:** se decidió **no reentrenar** (lo informó Julián): las pruebas les parecieron
  satisfactorias. Los números de arriba van al reporte como resultados y limitaciones. Servicio a mesas
  exige **cubrebocas y mandil** (cambio a propósito de Julián). Supervisor en la app, con Registros y
  Estadísticas.
  El folio 214 se borró de la base con su foto, a petición de Julián; la tabla de arriba **sí lo cuenta**
  (es el cubrebocas que no se detectó), así que las pruebas siguen siendo 25 aunque queden 24 registros.
- **2026-12-08 (tarde):** 10 verificaciones más en una oficina (folios 217 a 226). Con las del día 7 son
  **35**: cubrebocas 25 de 29 (0 falsos de 6), mandil 12 de 14 (2 falsos de 21), gorra 17 de 19 (**8 falsas de
  16**). Dos gorras falsas fueron sin pantalla detrás: la pantalla no es la única causa. Tercer «equipo
  completo» falso: 226 (un refrigerador negro tomado por mandil). Las prendas no vistas fueron con el teléfono,
  muy cerca o a contraluz (la app no revisa el encuadre). El reporte usa estos totales.
- **Siguiente:** publicar el dataset en Mendeley Data y hacer el reporte. Cada decisión nueva se anota en su
  sección y aquí, con fecha.
