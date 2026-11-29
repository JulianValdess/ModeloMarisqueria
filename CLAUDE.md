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

`modelo/` es de otra persona: no lo modifiques salvo que se pida explícitamente.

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
- **Umbral 0.5 por defecto y conviene alto:** un falso «sí trae cubrebocas» es mucho peor que
  mandar a reintentar.
- El modelo real valida que sus clases sean exactamente `gorra`, `cubrebocas`, `mandil`; si no,
  `/salud` da el error y `/detectar` responde 503.
- Pruebas: `pytest` desde `servicio-ia/`. Las del modo real fabrican un `.pt` con pesos al azar.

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

## Estado

- Estructura de carpetas, `.gitignore`, `README.md` y este archivo creados.
- Aún no hay código de aplicación.
- Pendiente: invitar a Maryjose como colaboradora (falta su usuario o correo de GitHub).
