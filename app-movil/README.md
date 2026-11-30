# higiene_movil (app-movil)

App Flutter del sistema de verificación de equipo de higiene. **Solo Android.**

Habla **únicamente** con la API del panel (`/api/...`); nunca con el servicio de Python.

## Qué hace (por ahora)

- **Acceso** con el número de empleado, sin contraseña. Lo valida con `GET /api/empleados/{numero}`:
  si no existe o está dado de baja, lo dice y no entra.
- **Recuerda** al empleado en el teléfono: la próxima vez entra directo (también sin red). Al abrir,
  revisa en segundo plano que el número siga activo. Con **Cerrar sesión** (menú de la esquina) se
  borra.
- **Navegación inferior:** Mi historial, Supervisión y Verificar (las tres aún en construcción; Mi
  historial ya muestra quién es y qué prendas le exige su área).
- **Si la API no responde**, muestra un mensaje claro con la dirección del servidor y un botón para
  intentar de nuevo.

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
  modelos/empleado.dart
  pantallas/              acceso, inicio (navegacion) y las tres secciones
test/                     cliente de la API, sesion y pantallas (con una API falsa)
```

Dependencias (todas oficiales de Dart/Flutter): `http`, `shared_preferences` y
`flutter_localizations` (textos del sistema en español).
