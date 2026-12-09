"""Pruebas del API en modo simulado: forma exacta de la respuesta y validaciones."""

import base64
import io

from PIL import Image

from conftest import archivos


def test_salud_en_modo_simulado(cliente_simulado):
    r = cliente_simulado.get("/salud")
    assert r.status_code == 200
    assert r.json() == {
        "estado": "ok",
        "modo_simulado": True,
        "modelo_cargado": True,
        "version_modelo": "simulado-0.1",
        "umbral": 0.6,
        "encuadre_disponible": True,
        "error": None,
    }


def test_detectar_devuelve_la_forma_exacta(cliente_simulado):
    r = cliente_simulado.post("/detectar", files=archivos(3))
    assert r.status_code == 200
    cuerpo = r.json()

    assert list(cuerpo) == ["version_modelo", "umbral", "cuadros_evaluados", "detecciones", "imagen_anotada_base64"]
    assert cuerpo["version_modelo"] == "simulado-0.1"
    assert cuerpo["umbral"] == 0.6
    assert cuerpo["cuadros_evaluados"] == 3
    assert [x["clase"] for x in cuerpo["detecciones"]] == ["gorra", "cubrebocas", "mandil"]

    for x in cuerpo["detecciones"]:
        assert list(x) == ["clase", "detectado", "confianza", "caja"]
        assert 0 <= x["confianza"] <= 1
        if x["detectado"]:
            assert len(x["caja"]) == 4
            x1, y1, x2, y2 = x["caja"]
            assert 0 <= x1 < x2 < 640 and 0 <= y1 < y2 < 480
        else:
            assert x["caja"] is None


def test_imagen_anotada_es_jpeg_del_mismo_tamano(cliente_simulado):
    cuerpo = cliente_simulado.post("/detectar", files=archivos(1, ancho=800, alto=600)).json()
    imagen = Image.open(io.BytesIO(base64.b64decode(cuerpo["imagen_anotada_base64"])))
    assert imagen.format == "JPEG"
    assert imagen.size == (800, 600)


def test_umbral_por_peticion(cliente_simulado):
    r = cliente_simulado.post("/detectar", files=archivos(2), data={"umbral": "0.8"})
    assert r.status_code == 200
    cuerpo = r.json()
    assert cuerpo["umbral"] == 0.8
    for x in cuerpo["detecciones"]:
        if x["detectado"]:
            assert x["confianza"] >= 0.8


def test_umbral_fuera_de_rango(cliente_simulado):
    assert cliente_simulado.post("/detectar", files=archivos(1), data={"umbral": "1.5"}).status_code == 422


def test_sin_imagenes(cliente_simulado):
    assert cliente_simulado.post("/detectar").status_code == 422


def test_archivo_que_no_es_imagen(cliente_simulado):
    r = cliente_simulado.post("/detectar", files=[("imagenes", ("nota.txt", b"hola", "text/plain"))])
    assert r.status_code == 400
    assert "nota.txt" in r.json()["detail"]


def test_demasiadas_imagenes(cliente_simulado):
    assert cliente_simulado.post("/detectar", files=archivos(11, ancho=32, alto=32)).status_code == 400


def test_cors_permite_localhost(cliente_simulado):
    r = cliente_simulado.get("/salud", headers={"Origin": "https://localhost:7208"})
    assert r.headers["access-control-allow-origin"] == "https://localhost:7208"


def test_cors_rechaza_otro_origen(cliente_simulado):
    r = cliente_simulado.get("/salud", headers={"Origin": "https://ejemplo.com"})
    assert "access-control-allow-origin" not in r.headers
