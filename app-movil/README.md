# higiene_movil (app-movil)

App Flutter del sistema de verificación de equipo de higiene. **Solo Android.**

Habla **únicamente** con la API del panel (`/api/...`); nunca con el servicio de Python.

## Qué hace

- **Splash** de 3 segundos con el logo de la marisquería sobre fondo negro al abrir la app.
- **Acceso** con el número de empleado, sin contraseña. Lo valida con `GET /api/empleados/{numero}`:
  si no existe o está dado de baja, lo dice y no entra.
- **Recuerda** al empleado en el teléfono: la próxima vez entra directo (también sin red). Al abrir,
  revisa en segundo plano que el número siga activo. Con **Cerrar sesión** (menú de la esquina) se
  borra.
- **Si la API no responde**, muestra un mensaje claro con la dirección del servidor y un botón para
  intentar de nuevo.

### Quién ve qué

| | Empleado | Supervisor |
|---|---|---|
| Mi historial | Sí | Sí |
| Supervisión, Registros, Estadísticas y Verificar | No | Sí |

El supervisor se marca en el panel: **Empleados → Editar → Es supervisor**. No es seguridad: no hay
contraseña, así que quien sepa el número del supervisor entra como tal.

Cada sección se actualiza sola al entrar a ella y al volver a la app, y también jalando la lista.

### Mi historial (seguimiento personal, no vigilancia)

- **Racha** de días seguidos cumpliendo, en grande, con un mensaje de ánimo, y el cumplimiento del mes.
- **Hoy:** «¡Hoy ya pasó el chequeo!», «Hoy le faltó: cubrebocas — todavía puede cumplir hoy» (en
  color de aviso, no de error) o «Hoy todavía no se verifica».
- **Sus verificaciones** recientes (fecha, resultado y qué faltó), con «Ver más». Al tocar una se abre
  la **imagen anotada** en grande (se puede acercar) y la confianza de cada prenda.
- Usa `.../resumen` y `.../verificaciones`.

### Supervisión

- Cuántos **ya pasaron** hoy y cuántos están **pendientes**, con filtro por área.
- **Quiénes todavía no pasan**: primero los que se verificaron y no cumplieron (con qué les faltó y a
  qué hora), después los que no se han verificado.
- **Hoy por área**. Usa `turno-actual` y `tableros/resumen`.

### Registros

- Las verificaciones de **todos** los empleados, con su foto, lo más reciente primero.
- Búsqueda por nombre o número y filtros de fecha, resultado y área (los mismos del panel).
- Al tocar una se abre la **imagen anotada** en grande y la confianza de cada prenda. Usa
  `GET /api/verificaciones`.

### Estadísticas

- Los **Tableros** del panel: tarjetas de hoy, cumplimiento por día, qué prenda falta más, por área, por
  hora y por empleado. Periodo de hoy, 7, 30 o 90 días, y filtro por área.
- Al tocar una gráfica se lee cada valor; también están en tabla. Usa `tableros/resumen`.

### Verificar (revisión en piso)

Para revisiones aleatorias a media jornada, fuera de la estación fija.

1. Se escribe el **número** de la persona (valida que exista y esté activa).
2. Se abre la **cámara** (por omisión la de atrás; botón para cambiarla) con una silueta de encuadre.
3. Cuenta regresiva de 3 y **ráfaga de 5 fotos** en unos 2 segundos.
4. Se mandan a `POST /api/verificaciones` (el panel llama al servicio de detección, cruza con lo que
   exige el área y guarda). El dispositivo queda como «App móvil · revisó <número de quien usa la app>».
5. **Resultado** verde o rojo con lo que falta y la imagen anotada, y **en voz**.

- La cámara solo está encendida mientras se usa: se apaga al cambiar de pestaña o al salir de la app.
- Si se corta la conexión **a medio envío**, la verificación pudo haberse guardado: la app lo dice así
  y pide revisar Supervisión antes de repetirla.
- **Voz** (`lib/voz.dart`): **no hay que instalar nada**. Si el teléfono tiene una voz en español, la app
  la usa y dice el nombre («Ana, falta gorra»). Si no, suena una grabación incluida en la app
  (`assets/voz/`), sin el nombre («Falta gorra») y sin internet. Las grabaciones se generan con
  `recursos/voz/generar_voces.ps1`.
- **Hora:** la API manda horas locales sin zona; el teléfono debe estar en la **misma zona horaria**
  que el panel (en un emulador nuevo suele venir en UTC: cámbiela).

## Configuración: la dirección del panel

Va en **`assets/config.json`** (no en el código):

```json
{
  "urlApi": "http://10.0.2.2:5122",
  "segundosEspera": 10
}
```

| Dónde corre la app | `urlApi` |
|---|---|
| Emulador de Android en la misma computadora que el panel | `http://10.0.2.2:5122` (el emulador ve así el `localhost` de la PC) |
| Teléfono real en la misma red Wi-Fi | `http://<IP de la PC>:5122`, p. ej. `http://192.168.1.50:5122` |

Después de cambiarlo hay que volver a compilar (`flutter run` o `flutter build apk`).

**Para un teléfono real**, el panel tiene que escuchar en la red y no solo en `localhost`:

```bash
cd panel/PanelHigiene
dotnet run --urls http://0.0.0.0:5122
```

y el firewall de Windows debe permitir el puerto 5122. La app usa `http` (sin certificado) porque es
un proyecto escolar en red local; por eso el `AndroidManifest.xml` permite tráfico sin cifrar.

## Correrla

Requisitos: Flutter 3.41 o más nuevo y el SDK de Android (`flutter doctor`).

```bash
cd app-movil
flutter pub get
flutter run            # con un emulador abierto o un teléfono conectado
flutter test           # pruebas
flutter build apk      # APK en build/app/outputs/flutter-apk/
```

## Estructura

```
lib/
  main.dart               arranque, tema y "con sesion -> inicio / sin sesion -> acceso"
  configuracion.dart      lee assets/config.json
  sesion.dart             entrar, recordar y cerrar sesion (shared_preferences)
  api/cliente_api.dart    llamadas a la API y errores con mensaje claro (ErrorApi)
  formato.dart            fechas ("Hoy, 16:33") y textos en espanol
  modelos/                empleado, historial (resumen, verificaciones) y supervision (turno, tableros)
  pantallas/              acceso, inicio (navegacion), historial, detalle, supervision, verificar
test/                     cliente de la API, sesion y pantallas (con una API falsa)
```

Dependencias: `http`, `shared_preferences`, `flutter_localizations` y `camera` (oficiales de
Dart/Flutter) y `flutter_tts` (MIT).
