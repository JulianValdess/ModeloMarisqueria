"""Reglas del encuadre con puntos inventados (sin cargar el modelo de pose) y el API."""

import pytest
from fastapi.testclient import TestClient

from app.configuracion import Configuracion
from app.encuadre import CADERA_DER, CADERA_IZQ, HOMBRO_DER, HOMBRO_IZQ, NARIZ, Persona, evaluar
from app.main import crear_app
from conftest import archivos, imagen_jpeg

PROPORCION = 3 / 4


def persona(nariz=(0.5, 0.25), hombros=(0.23, 0.77), y_hombros=0.42, y_cadera=0.93,
            conf_cadera=0.95, conf_hombros=0.95, alto=0.9) -> Persona:
    puntos = [(0.0, 0.0, 0.0)] * 17
    puntos[NARIZ] = (*nariz, 0.99)
    puntos[HOMBRO_IZQ] = (hombros[1], y_hombros, conf_hombros)
    puntos[HOMBRO_DER] = (hombros[0], y_hombros, conf_hombros)
    puntos[CADERA_IZQ] = (0.62, y_cadera, conf_cadera)
    puntos[CADERA_DER] = (0.38, y_cadera, conf_cadera)
    return Persona(alto, puntos)


@pytest.mark.parametrize("personas, esperado", [
    ([persona()], "listo"),
    ([], "sin_persona"),
    ([persona(), persona(alto=0.8)], "una_persona"),
    ([persona(), persona(alto=0.3)], "listo"),  # alguien al fondo no estorba
    # Foto real 180 de la Estacion: sentado y muy cerca, la cadera no se ve.
    ([persona(nariz=(0.51, 0.24), hombros=(0.06, 0.91), y_hombros=0.61, y_cadera=1.0, conf_cadera=0.0)], "alejese"),
    ([persona(nariz=(0.5, 0.05))], "alejese"),  # la cabeza casi se sale
    ([persona(hombros=(0.42, 0.58), y_hombros=0.40, y_cadera=0.60)], "acerquese"),
    ([persona(hombros=(0.45, 0.99))], "centrese"),
    ([persona(hombros=(0.43, 0.57))], "de_frente"),  # de lado
    ([persona(conf_hombros=0.2)], "de_frente"),
])
def test_indicacion(personas, esperado):
    assert evaluar(personas, PROPORCION) == esperado


def test_api_simulado_siempre_listo(cliente_simulado):
    r = cliente_simulado.post("/encuadre", files={"imagen": ("c.jpg", imagen_jpeg(), "image/jpeg")})
    assert r.status_code == 200
    assert r.json() == {"listo": True, "indicacion": "listo"}


def test_api_rechaza_lo_que_no_es_imagen(cliente_simulado):
    assert cliente_simulado.post("/encuadre", files={"imagen": ("c.jpg", b"texto", "image/jpeg")}).status_code == 400


def test_sin_modelo_de_pose_responde_503_y_no_tumba_el_servicio(tmp_path):
    config = Configuracion(_env_file=None, modo_simulado=False, ruta_modelo=tmp_path / "best.pt",
                           ruta_modelo_pose=tmp_path / "no-hay.pt")
    with TestClient(crear_app(config)) as cliente:
        assert cliente.get("/salud").json()["encuadre_disponible"] is False
        r = cliente.post("/encuadre", files={"imagen": archivos(1)[0][1]})
        assert r.status_code == 503
