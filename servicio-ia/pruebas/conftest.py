import io

import pytest
from fastapi.testclient import TestClient
from PIL import Image

from app.configuracion import Configuracion
from app.main import crear_app


def imagen_jpeg(ancho: int = 640, alto: int = 480, color: str = "gray") -> bytes:
    bufer = io.BytesIO()
    Image.new("RGB", (ancho, alto), color).save(bufer, format="JPEG")
    return bufer.getvalue()


def archivos(n: int, **kwargs) -> list[tuple[str, tuple[str, bytes, str]]]:
    """n imagenes listas para mandar como multipart en el campo 'imagenes'."""
    return [("imagenes", (f"cuadro{i}.jpg", imagen_jpeg(**kwargs), "image/jpeg")) for i in range(n)]


@pytest.fixture
def cliente_simulado():
    config = Configuracion(_env_file=None, modo_simulado=True, semilla_simulado=7)
    with TestClient(crear_app(config)) as cliente:
        yield cliente
