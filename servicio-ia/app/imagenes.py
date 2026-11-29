"""Lectura de las imagenes recibidas y dibujo de la imagen anotada."""

import base64
import io

from PIL import Image, ImageDraw, ImageFont, ImageOps, UnidentifiedImageError

from app.configuracion import CLASES
from app.rafaga import ResultadoPrenda

VERDE = (22, 163, 74)
ROJO = (220, 38, 38)
BLANCO = (255, 255, 255)


class ImagenInvalida(Exception):
    pass


def leer_imagen(contenido: bytes, nombre: str) -> Image.Image:
    """Abre una imagen (JPEG, PNG...) y la deja en RGB y con la orientacion correcta."""
    if not contenido:
        raise ImagenInvalida(f"La imagen '{nombre}' esta vacia.")
    try:
        imagen = Image.open(io.BytesIO(contenido))
        imagen.load()
    except (UnidentifiedImageError, OSError) as e:
        raise ImagenInvalida(f"El archivo '{nombre}' no es una imagen valida.") from e
    # Las fotos de celular traen la rotacion en los metadatos EXIF.
    return ImageOps.exif_transpose(imagen).convert("RGB")


def anotar(imagen: Image.Image, prendas: list[ResultadoPrenda], obligatorias: list[str] | None = None) -> Image.Image:
    """
    Dibuja la evidencia: una caja verde con su confianza por cada prenda detectada y,
    arriba, una franja que dice si cumple o que prendas OBLIGATORIAS faltan.
    """
    anotada = imagen.copy()
    dibujo = ImageDraw.Draw(anotada)
    tamano_letra = max(14, anotada.height // 30)
    letra = ImageFont.load_default(size=tamano_letra)
    grosor = max(2, anotada.width // 250)

    alto_franja = tamano_letra + 12

    for p in prendas:
        if p.detectado and p.caja:
            dibujo.rectangle(p.caja, outline=VERDE, width=grosor)
            texto = f"{p.clase} {p.confianza:.2f}"
            x, y = p.caja[0], p.caja[1] - tamano_letra - 6
            if y < alto_franja + 3:
                # Arriba no cabe (la franja la taparia): la etiqueta va dentro de la caja,
                # y nunca mas arriba que el borde inferior de la franja.
                y = max(p.caja[1] + grosor + 3, alto_franja + 3)
            fondo = dibujo.textbbox((x, y), texto, font=letra)
            dibujo.rectangle((fondo[0] - 3, fondo[1] - 3, fondo[2] + 3, fondo[3] + 3), fill=VERDE)
            dibujo.text((x, y), texto, fill=BLANCO, font=letra)

    franja, cumple = texto_franja(prendas, obligatorias)
    dibujo.rectangle((0, 0, anotada.width, alto_franja), fill=VERDE if cumple else ROJO)
    dibujo.text((8, 5), franja, fill=BLANCO, font=letra)
    return anotada


def texto_franja(prendas: list[ResultadoPrenda], obligatorias: list[str] | None = None) -> tuple[str, bool]:
    """
    Texto de la franja de arriba y si cumple. Solo cuentan las prendas OBLIGATORIAS (las que
    pide el area del empleado; si no se indican, las tres), para que la evidencia diga lo mismo
    que el registro del panel.
    """
    obligatorias = list(CLASES) if obligatorias is None else obligatorias
    exigidas = [p.clase for p in prendas if p.clase in obligatorias]
    faltan = [p.clase for p in prendas if p.clase in obligatorias and not p.detectado]
    if faltan:
        return "FALTA: " + ", ".join(faltan), False
    if exigidas:
        return "COMPLETO: " + ", ".join(exigidas), True
    return "COMPLETO: sin prendas exigidas", True


def a_base64_jpeg(imagen: Image.Image) -> str:
    bufer = io.BytesIO()
    imagen.save(bufer, format="JPEG", quality=85)
    return base64.b64encode(bufer.getvalue()).decode("ascii")
