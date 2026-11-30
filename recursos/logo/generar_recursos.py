"""
Genera todos los recursos graficos a partir del logo original (Logo_Marisqueria.jpeg).

Uso (desde la raiz del repositorio, con el entorno de servicio-ia, que ya trae Pillow):

    servicio-ia/.venv/Scripts/python recursos/logo/generar_recursos.py

Genera:
  Panel  (panel/PanelHigiene/wwwroot)
    favicon.ico                 icono de la pestana del navegador
    img/logo.png                logo sin fondo, para el menu
    img/fondo-contorno.png      contorno del logo en blanco y negro (fondo del panel)
  App    (app-movil/android/app/src/main/res)
    mipmap-*/ic_launcher.png              icono "clasico" (Android 7 y anteriores)
    mipmap-*/ic_launcher_foreground.png   frente del icono adaptativo (Android 8+)
    drawable-*/splash_logo.png            logo del splash (pantalla de arranque, foto original)
  App    (app-movil/assets/splash)
    logo_splash.jpg                       la misma foto para la pantalla de Flutter (3 s)

Si cambia el logo, basta con reemplazar el .jpeg y volver a correr este script.
"""

from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageOps

AQUI = Path(__file__).resolve().parent
RAIZ = AQUI.parent.parent
ORIGINAL = AQUI / "Logo_Marisqueria.jpeg"
PANEL = RAIZ / "panel" / "PanelHigiene" / "wwwroot"
RES = RAIZ / "app-movil" / "android" / "app" / "src" / "main" / "res"
ASSETS_SPLASH = RAIZ / "app-movil" / "assets" / "splash"

# Parte de los 240 dp del splash que ocupa el logo (en la app: 0.58 * 240 = 139 dp de ancho).
SPLASH_OCUPA = 0.58

# Densidades de Android: factor contra mdpi (1 dp = factor px).
DENSIDADES = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}


def logo_sin_fondo() -> Image.Image:
    """
    El logo viene sobre fondo negro. Se rellena desde las cuatro esquinas lo que es casi negro
    (el fondo) y se vuelve transparente. El borde blanco tipo calcomania detiene el relleno, asi
    que los contornos negros de adentro del dibujo se conservan.
    """
    rgb = Image.open(ORIGINAL).convert("RGB")
    marca = (255, 0, 255)
    rellenado = rgb.copy()
    for esquina in [(0, 0), (rgb.width - 1, 0), (0, rgb.height - 1), (rgb.width - 1, rgb.height - 1)]:
        if rellenado.getpixel(esquina) != marca:
            ImageDraw.floodfill(rellenado, esquina, marca, thresh=70)

    alfa = Image.new("L", rgb.size, 255)
    pixeles_relleno = rellenado.load()
    pixeles_alfa = alfa.load()
    for y in range(rgb.height):
        for x in range(rgb.width):
            if pixeles_relleno[x, y] == marca:
                pixeles_alfa[x, y] = 0
    # Suaviza un poco la orilla para que no se vea dentada.
    alfa = alfa.filter(ImageFilter.GaussianBlur(1))

    logo = rgb.convert("RGBA")
    logo.putalpha(alfa)
    return logo.crop(logo.getbbox())  # sin margen vacio alrededor


def encajar(logo: Image.Image, lado: int, ocupa: float, fondo=(0, 0, 0, 0)) -> Image.Image:
    """El logo centrado en un cuadrado de `lado` px, ocupando `ocupa` (0-1) del lado."""
    lienzo = Image.new("RGBA", (lado, lado), fondo)
    maximo = int(lado * ocupa)
    copia = logo.copy()
    copia.thumbnail((maximo, maximo), Image.LANCZOS)
    lienzo.alpha_composite(copia, ((lado - copia.width) // 2, (lado - copia.height) // 2))
    return lienzo


def contorno(logo: Image.Image) -> Image.Image:
    """Lineas del dibujo en negro sobre transparente (la transparencia final la pone el CSS)."""
    gris = Image.new("RGB", logo.size, "white")
    gris.paste(logo, mask=logo.getchannel("A"))
    gris = ImageOps.grayscale(gris).filter(ImageFilter.GaussianBlur(1.2))
    bordes = gris.filter(ImageFilter.FIND_EDGES)
    bordes = bordes.point(lambda v: 255 if v > 28 else 0).filter(ImageFilter.MaxFilter(3))
    # La silueta exterior tambien, para que se lea la forma del logo.
    silueta = logo.getchannel("A").point(lambda v: 255 if v > 128 else 0)
    borde_silueta = silueta.filter(ImageFilter.FIND_EDGES).filter(ImageFilter.MaxFilter(5))
    lineas = Image.eval(Image.merge("RGB", [bordes, borde_silueta, bordes]).convert("L"), lambda v: v)
    lineas = Image.composite(Image.new("L", logo.size, 255), lineas, borde_silueta)
    # El detector de bordes marca tambien la orilla de la imagen: se borra ese marco.
    ImageDraw.Draw(lineas).rectangle((0, 0, lineas.width - 1, lineas.height - 1), outline=0, width=4)

    salida = Image.new("RGBA", logo.size, (0, 0, 0, 0))
    salida.putalpha(lineas)  # negro donde hay linea
    return salida


def principal() -> None:
    logo = logo_sin_fondo()
    print(f"logo sin fondo: {logo.size}")

    # ---------- Panel ----------
    (PANEL / "img").mkdir(parents=True, exist_ok=True)
    encajar(logo, 256, 1.0).save(PANEL / "img" / "logo.png", optimize=True)
    encajar(logo, 256, 1.0).save(PANEL / "favicon.ico", sizes=[(16, 16), (32, 32), (48, 48), (64, 64)])
    fondo = contorno(logo)
    fondo.thumbnail((1000, 1000), Image.LANCZOS)
    fondo.save(PANEL / "img" / "fondo-contorno.png", optimize=True)

    # ---------- App: iconos ----------
    for nombre, f in DENSIDADES.items():
        carpeta = RES / f"mipmap-{nombre}"
        carpeta.mkdir(parents=True, exist_ok=True)
        # Clasico: 48 dp, logo sobre blanco con esquinas redondeadas.
        lado = int(48 * f)
        clasico = encajar(logo, lado, 0.92)
        fondo_blanco = Image.new("RGBA", (lado, lado), (0, 0, 0, 0))
        ImageDraw.Draw(fondo_blanco).rounded_rectangle((0, 0, lado - 1, lado - 1), radius=lado // 5, fill="white")
        fondo_blanco.alpha_composite(clasico)
        fondo_blanco.save(carpeta / "ic_launcher.png", optimize=True)
        # Adaptativo: 108 dp; Android recorta con su mascara, lo seguro son los 66 dp del centro.
        encajar(logo, int(108 * f), 0.64).save(carpeta / "ic_launcher_foreground.png", optimize=True)

    # ---------- App: splash ----------
    # Decision del usuario: fondo NEGRO y la foto ORIGINAL (que ya trae fondo negro, asi se funde).
    # Android 12+ muestra el icono del splash en 240 dp y lo recorta en un circulo de 160 dp:
    # el dibujo debe caber en ese circulo (lo que se recorta es fondo negro).
    original = Image.open(ORIGINAL).convert("RGBA")
    for nombre, f in DENSIDADES.items():
        carpeta = RES / f"drawable-{nombre}"
        carpeta.mkdir(parents=True, exist_ok=True)
        encajar(original, int(240 * f), SPLASH_OCUPA).save(carpeta / "splash_logo.png", optimize=True)
    # La misma imagen para la pantalla de Flutter que sigue al splash nativo (hasta 3 s): asi el
    # cambio de una a otra no se nota. Tamano en la app: SPLASH_OCUPA * 240 dp de ancho.
    ASSETS_SPLASH.mkdir(parents=True, exist_ok=True)
    copia = original.convert("RGB")
    copia.thumbnail((640, 640), Image.LANCZOS)
    copia.save(ASSETS_SPLASH / "logo_splash.jpg", quality=90)

    print("Listo: panel (favicon, logo, fondo) y app (iconos y splash).")


if __name__ == "__main__":
    principal()
