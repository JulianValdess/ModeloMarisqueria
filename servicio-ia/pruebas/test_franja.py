"""La franja de la imagen anotada solo cuenta las prendas que exige el area."""

from app.imagenes import texto_franja
from app.rafaga import ResultadoPrenda
from conftest import archivos


def prendas(gorra: bool, cubrebocas: bool, mandil: bool) -> list[ResultadoPrenda]:
    return [
        ResultadoPrenda("gorra", gorra, 0.9 if gorra else 0.1, [0, 0, 1, 1] if gorra else None),
        ResultadoPrenda("cubrebocas", cubrebocas, 0.9 if cubrebocas else 0.1, [0, 0, 1, 1] if cubrebocas else None),
        ResultadoPrenda("mandil", mandil, 0.9 if mandil else 0.1, [0, 0, 1, 1] if mandil else None),
    ]


def test_sin_obligatorias_cuentan_las_tres():
    assert texto_franja(prendas(True, False, False)) == ("FALTA: cubrebocas, mandil", False)
    assert texto_franja(prendas(True, True, True)) == ("COMPLETO: gorra, cubrebocas, mandil", True)


def test_solo_falta_lo_que_exige_el_area():
    # Servicio a mesas: no pide mandil.
    assert texto_franja(prendas(True, False, False), ["gorra", "cubrebocas"]) == ("FALTA: cubrebocas", False)
    assert texto_franja(prendas(True, True, False), ["gorra", "cubrebocas"]) == ("COMPLETO: gorra, cubrebocas", True)


def test_area_que_no_exige_nada():
    assert texto_franja(prendas(False, False, False), []) == ("COMPLETO: sin prendas exigidas", True)


def test_api_acepta_obligatorias(cliente_simulado):
    r = cliente_simulado.post("/detectar", files=archivos(1),
                              data={"obligatorias": ["gorra", "mandil"]})
    assert r.status_code == 200
    # La respuesta no cambia de forma: siguen viniendo las tres prendas.
    assert [x["clase"] for x in r.json()["detecciones"]] == ["gorra", "cubrebocas", "mandil"]


def test_api_obligatorias_vacia(cliente_simulado):
    assert cliente_simulado.post("/detectar", files=archivos(1), data={"obligatorias": [""]}).status_code == 200


def test_api_rechaza_prenda_desconocida(cliente_simulado):
    r = cliente_simulado.post("/detectar", files=archivos(1), data={"obligatorias": ["gorra", "guantes"]})
    assert r.status_code == 400
    assert "guantes" in r.json()["detail"]
