# Instalación en una computadora nueva

Guía paso a paso para dejar **todo el proyecto corriendo** en una PC con Windows que no tiene nada
instalado: base de datos, servicio de detección, panel web y app Android.

> **Se mantiene al día.** Cada cambio que agregue un programa, una versión, un paso o una
> configuración se anota aquí en el mismo commit. Última revisión: **2026-11-29**.

Tiempo aproximado: 1 a 2 horas (la mayor parte son descargas).

---

## 0. Resumen: qué se instala

| Programa | Versión probada | Para qué |
|---|---|---|
| Git | cualquiera reciente | Bajar el repositorio |
| .NET SDK | **10** (probado con 10.0.401) | Panel web y su API |
| SQL Server **Express** | 2022 o más nuevo | Base de datos local `.\SQLEXPRESS` |
| `sqlcmd` (opcional) | el que trae SQL Server | Consultar la base desde la consola |
| Python | **3.13** (probado con 3.13.17) | Servicio de detección (FastAPI + YOLO) |
| Driver de NVIDIA (opcional) | con CUDA 13.2 o más nuevo | Solo para **entrenar** el modelo en la GPU (sección 10) |
| Flutter | **3.41 o más nuevo** (probado con 3.47.8) | App móvil |
| Android Studio | el más reciente | SDK de Android y emulador |
| Navegador | Chrome o Edge | Panel; la Estación usa la cámara y la voz del navegador |
| Cámara web | — | Estación del panel |

Todo es gratuito. Nada usa la nube: todo corre en la misma PC (o en la red local).

---

## 1. Instalar los programas

Abra **PowerShell** (no hace falta como administrador salvo donde se indique). La forma más rápida es
`winget`, que ya viene en Windows 11:

```powershell
winget install --id Git.Git -e
winget install --id Microsoft.DotNet.SDK.10 -e
winget install --id Python.Python.3.13 -e
winget install --id Google.AndroidStudio -e
```

**Cierre y vuelva a abrir PowerShell** para que reconozca los programas nuevos. Compruebe:

```powershell
git --version
dotnet --version      # debe empezar con 10.
py -3.13 --version    # Python 3.13.x
```

### 1.1 SQL Server Express

1. Descargue el instalador de **SQL Server Express** desde el sitio de Microsoft
   (busque «SQL Server Express download»).
2. Elija la instalación **Básica**. Deje el nombre de instancia **`SQLEXPRESS`** (el que viene).
3. Al terminar no hace falta configurar usuarios: el panel entra con **autenticación de Windows**.

Comprobar (si tiene `sqlcmd`; si no, instale *SQL Server Management Studio* o
`winget install --id Microsoft.Sqlcmd -e`):

```powershell
sqlcmd -S .\SQLEXPRESS -E -C -Q "SELECT @@VERSION"
```

> Si la instancia se llama distinto, hay que cambiar la cadena de conexión (paso 3.1).

### 1.2 Flutter y Android

1. Descargue el **SDK de Flutter** (zip, canal *stable*) de la página oficial de Flutter y
   descomprímalo en una ruta **sin espacios ni acentos**, por ejemplo `C:\src\flutter`.
2. Agregue `C:\src\flutter\bin` a la variable de entorno **Path** (Configuración › Sistema ›
   Información › Configuración avanzada › Variables de entorno).
3. Abra **Android Studio** una vez y deje que termine el asistente: instala el **Android SDK**.
   En *More Actions › SDK Manager › SDK Tools* marque **Android SDK Command-line Tools** y aplique.
4. En *More Actions › Virtual Device Manager* cree un emulador (por ejemplo *Medium Phone*, con la
   imagen de Android más reciente).
5. En una PowerShell nueva:

   ```powershell
   flutter doctor --android-licenses   # acepte todo con "y"
   flutter doctor                      # "Android toolchain" debe salir en verde
   ```

   Los avisos de Visual Studio, Chrome o Web en `flutter doctor` no importan: la app es solo Android.

---

## 2. Bajar el repositorio

El repositorio es **privado** (`JulianValdess/ModeloMarisqueria`): la cuenta de GitHub que lo baje
debe ser colaboradora. Al clonar, Git abre el navegador para iniciar sesión.

```powershell
mkdir C:\escuela; cd C:\escuela
git clone https://github.com/JulianValdess/ModeloMarisqueria.git
cd ModeloMarisqueria
```

Todo el código está en `main`, que es la rama que se clona por omisión.

**No vuelva a clonar** cuando haya cambios nuevos: en esta misma carpeta, `git switch main` y
`git pull` (ver «Cómo trabajamos con git» en el README).

---

## 3. Base de datos y panel web

### 3.1 Configuración (solo la primera vez)

```powershell
cd panel\PanelHigiene
copy appsettings.Development.ejemplo.json appsettings.Development.json
dotnet tool install -g dotnet-ef        # si ya lo tiene: dotnet tool update -g dotnet-ef
```

`appsettings.Development.json` no va en git. Ahí está la cadena de conexión; si su instancia no es
`.\SQLEXPRESS`, cámbiela en `ConnectionStrings:Higiene`.

### 3.2 Crear la base

Las migraciones ya están en el repositorio (`Datos/Migraciones`); solo se aplican:

```powershell
dotnet ef database update
```

Crea la base `PanelHigiene` con sus tablas. Al arrancar el panel en modo desarrollo se cargan
**3 áreas y 8 empleados de prueba** si la base está vacía (números 1001, 1002, 2001, 2002…). El
`3003` es supervisor: en la app ve los registros y estadísticas de todos. Se cambia en **Empleados → Editar**.

Si **ya tenía la base** y bajó cambios con `git pull`, corra otra vez `dotnet ef database update`: aplica
solo las migraciones que falten, sin borrar datos.

### 3.3 Arrancar el panel

```powershell
dotnet run --launch-profile http
```

- Panel: <http://localhost:5122>
- API para la app (documentación y pruebas): <http://localhost:5122/swagger>

Para que lo vea **un teléfono real** en la misma red Wi-Fi, arránquelo escuchando en la red:

```powershell
dotnet run --launch-profile http --urls http://0.0.0.0:5122
```

y permita el puerto en el firewall (PowerShell **como administrador**, una sola vez):

```powershell
New-NetFirewallRule -DisplayName "Panel Higiene 5122" -Direction Inbound -Protocol TCP -LocalPort 5122 -Action Allow -Profile Private
```

> La cámara del navegador (Estación) solo funciona en `localhost` o con `https`. Abra la Estación
> desde la misma PC donde corre el panel.

---

## 4. Servicio de detección (servicio-ia)

En **otra** PowerShell, desde la raíz del repositorio:

```powershell
cd servicio-ia
py -3.13 -m venv .venv
.venv\Scripts\activate
pip install -r requirements.txt        # tarda: descarga torch (cientos de MB)
copy .env.ejemplo .env
```

Arrancarlo (cada vez):

```powershell
cd servicio-ia
.venv\Scripts\activate
uvicorn app.main:app --port 8000
```

- Estado: <http://localhost:8000/salud>
- Por omisión corre en **modo simulado** (`MODO_SIMULADO=true` en `.env`): inventa detecciones
  coherentes, sirve para probar todo sin el modelo.
- **Con el modelo real:** descargue `best.pt` del *Release* de GitHub del repositorio, guárdelo en
  `servicio-ia\modelos\best.pt`, ponga `MODO_SIMULADO=false` y
  `VERSION_MODELO` con la versión del Release (p. ej. `v1.0`) en `.env` y reinicie. `/salud` debe decir
  `"modelo_cargado": true`.
- **Modelo de pose** (para que la Estación espere a que la persona esté dentro de la silueta). Se
  descarga una sola vez, con internet, desde `servicio-ia` y con el `.venv` activado. Después reinicie:

  ```powershell
  python -c "from ultralytics import YOLO; YOLO('modelos/yolov8n-pose.pt')"
  ```

  `/salud` debe decir `"encuadre_disponible": true`. Hágalo antes de una demostración sin internet. Para
  apagar esta revisión: `"ExigirEncuadre": false` en `panel\PanelHigieneppsettings.json` y reinicie el panel.

Si `pip` falla con `torch`, revise que sea Python **3.13** de 64 bits (`py -3.13 -c "import struct; print(struct.calcsize('P')*8)"` → 64).

---

## 5. App móvil (Android)

### 5.1 Dirección del panel

En `app-movil\assets\config.json`:

| Dónde corre la app | `urlApi` |
|---|---|
| Emulador en la misma PC que el panel | `http://10.0.2.2:5122` (ya viene así) |
| Teléfono real en la misma red | `http://<IP de la PC>:5122` (la IP sale con `ipconfig`, «Dirección IPv4») |

### 5.2 Correrla

Con el emulador abierto (desde Android Studio) o un teléfono conectado por USB con *Depuración USB*:

```powershell
cd app-movil
flutter pub get
flutter run
```

La primera compilación tarda varios minutos (Gradle descarga dependencias).

Para instalarla en un teléfono sin cable: `flutter build apk`, copie
`build\app\outputs\flutter-apk\app-release.apk` al teléfono y ábralo (pide permitir «orígenes
desconocidos»).

### 5.3 Ajustes del teléfono o emulador

- **Zona horaria igual a la de la PC.** El emulador nuevo viene en UTC y entonces «Hoy/Ayer» no
  cuadran. Cámbiela en *Ajustes › Sistema › Fecha y hora*, o:

  ```powershell
  adb shell cmd alarm set-timezone America/Mexico_City
  ```

  (`adb` está en `%LOCALAPPDATA%\Android\Sdk\platform-tools`.)
- **Voz**: no hay que instalar nada, la app trae sus grabaciones. *Opcional:* para que también diga el
  nombre de la persona, instale el español en *Ajustes › Accesibilidad › Texto a voz*.
- **Cámara**: la app la pide al entrar a «Verificar». En el emulador la cámara es una escena virtual.

---

## 6. Orden para arrancar todo (cada vez)

1. SQL Server ya arranca solo con Windows.
2. PowerShell 1 — servicio: `cd servicio-ia; .venv\Scripts\activate; uvicorn app.main:app --port 8000`
3. PowerShell 2 — panel: `cd panel\PanelHigiene; dotnet run --launch-profile http`
4. Navegador: <http://localhost:5122>
5. Emulador o teléfono y `cd app-movil; flutter run` (o la APK instalada).

## 7. Comprobar que todo funciona

| Prueba | Debe pasar |
|---|---|
| <http://localhost:8000/salud> | Responde con `"estado"` y el modo |
| <http://localhost:5122> | Se ve el panel con el logo de la marisquería |
| Estación: número `1001`, mirar a la cámara | Dice el resultado en voz alta y aparece en Registros |
| App: entrar con `1001` | Mi historial con su racha |
| App: entrar con un supervisor (`3003`) | Cinco secciones; en Registros se ven todos, con su foto |
| App › Verificar con `2001` | Resultado en verde o rojo y aparece en Registros del panel |
| Pruebas automáticas | `cd panel\PanelHigiene; dotnet build` · `cd app-movil; flutter test` · `cd servicio-ia; pytest` |

## 8. Problemas conocidos

| Síntoma | Causa y arreglo |
|---|---|
| `dotnet ef` no se reconoce | Cierre y abra PowerShell tras instalarlo; o `dotnet tool install -g dotnet-ef` |
| «A network-related or instance-specific error» al migrar | SQL Server Express no está instalado o la instancia no se llama `SQLEXPRESS` (paso 1.1 y 3.1) |
| La Estación dice que el servicio no responde | Falta arrancar el servicio (paso 4); el panel lo busca en `http://localhost:8000` (`appsettings.json` › `ServicioIa:Url`) |
| La app dice que no puede conectar con el servidor | El panel no corre, la `urlApi` es incorrecta, o (teléfono real) falta `--urls http://0.0.0.0:5122` y el firewall |
| «Hoy» en el panel y «Ayer» en la app | Zona horaria del teléfono (paso 5.3) |
| La app no habla | Suba el volumen **multimedia** del teléfono (no el de llamada) |
| La PC se queda sin memoria al compilar la app | `cd app-movil\android; .\gradlew --stop` después de compilar |
| `flutter` no se reconoce | Falta `C:\src\flutter\bin` en Path (paso 1.2) |

## 9. Logo, íconos y fondo

El logo original está en `recursos/logo/Logo_Marisqueria.jpeg`. Los íconos de la app, el splash, el
favicon y el fondo del panel **ya vienen generados** en el repositorio. Solo si cambia el logo:

```powershell
servicio-ia\.venv\Scripts\python recursos\logo\generar_recursos.py
```

## 10. Entrenar el modelo (opcional, solo `modelo/`)

Solo hace falta para volver a entrenar; para usar el sistema basta el `best.pt` del *Release*. Se
necesita una tarjeta NVIDIA (probado con una RTX 3050 de 4 GB). Desde la raíz del repositorio:

```powershell
cd modelo
py -3.13 -m venv .venv
.venv\Scripts\activate
# PRIMERO torch con CUDA: el de PyPI es solo para procesador y entrenaría en CPU sin avisar.
pip install torch==2.15.0 torchvision==0.29.2 --index-url https://download.pytorch.org/whl/cu132
pip install ultralytics==8.4.221 opencv-python==5.1.0.95
python -c "import torch; print(torch.cuda.is_available(), torch.cuda.get_device_name(0))"
```

La última línea debe decir `True` y el nombre de la tarjeta. Si dice `False`, no entrene: revise el
driver (`nvidia-smi`) y que torch diga `+cu132` en `pip show torch`.

El dataset se descarga de [Mendeley Data](https://doi.org/10.17632/jxyfx9rxwm.1) a `modelo\dataset\` (no va en git). Para prepararlo
desde las fotos originales:

1. `python renombrar_fotos.py <carpeta de las fotos>` (la que contiene `Persona1`, `Persona2`…): copia las fotos a `dataset\renombradas\` como
   `pNN_eX_celular_NNN.jpg` y escribe `dataset\manifiesto.csv`.
2. Se etiquetan en Roboflow y se exportan como YOLOv8, todo en un solo split, con Auto-Orient y
   sin aumento ni resize. El zip se descomprime en `dataset\roboflow_v1\`.
3. `python armar_particion.py`: arma `dataset\particion\` (validación: p02 y p04).

Corridas y resultados (todo queda en `modelo\resultados\`, que no va en git):

```powershell
python 26b_IASC_PF_MaryjoseQuinonesHernandez.py --lista    # corridas y cuáles ya se hicieron
python 26b_IASC_PF_MaryjoseQuinonesHernandez.py base       # entrena una corrida
python 26b_IASC_PF_MaryjoseQuinonesHernandez.py --retomar base   # sigue una corrida interrumpida
python tabla_umbrales.py base                               # errores por umbral de confianza
python graficas.py                                          # gráficas del reporte
```
