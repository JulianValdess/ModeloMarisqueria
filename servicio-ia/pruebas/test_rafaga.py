"""Pruebas de la decision por mayoria en una rafaga de cuadros."""

import pytest

from app.rafaga import DeteccionCuadro, combinar


def d(confianza: float, caja=(0, 0, 10, 10)) -> DeteccionCuadro:
    return DeteccionCuadro(confianza, list(caja))


def prenda(resultado, clase):
    return next(p for p in resultado.prendas if p.clase == clase)


def test_detectada_en_dos_de_tres_cuadros():
    cuadros = [{"gorra": d(0.9)}, {"gorra": d(0.8)}, {"gorra": d(0.3)}]
    gorra = prenda(combinar(cuadros, 0.5), "gorra")
    assert gorra.detectado
    # Promedio solo de los cuadros donde se vio (0.9 y 0.8), no del de 0.3.
    assert gorra.confianza == pytest.approx(0.85)


def test_uno_de_tres_no_alcanza():
    cuadros = [{"mandil": d(0.95)}, {}, {"mandil": d(0.2)}]
    mandil = prenda(combinar(cuadros, 0.5), "mandil")
    assert not mandil.detectado
    assert mandil.caja is None
    # No detectada: promedio de su mejor confianza en todos los cuadros (0 donde no aparecio).
    assert mandil.confianza == pytest.approx((0.95 + 0 + 0.2) / 3, abs=1e-4)


def test_empate_no_es_mayoria():
    # 1 de 2 es exactamente la mitad: tiene que ser MAS de la mitad.
    cuadros = [{"cubrebocas": d(0.9)}, {"cubrebocas": d(0.1)}]
    assert not prenda(combinar(cuadros, 0.5), "cubrebocas").detectado


def test_un_solo_cuadro():
    resultado = combinar([{"gorra": d(0.7), "mandil": d(0.4)}], 0.5)
    assert prenda(resultado, "gorra").detectado
    assert not prenda(resultado, "mandil").detectado
    assert not prenda(resultado, "cubrebocas").detectado
    assert prenda(resultado, "cubrebocas").confianza == 0


def test_el_umbral_decide():
    cuadros = [{"gorra": d(0.6)}, {"gorra": d(0.65)}]
    assert prenda(combinar(cuadros, 0.5), "gorra").detectado
    assert not prenda(combinar(cuadros, 0.7), "gorra").detectado


def test_siempre_devuelve_las_tres_prendas_en_orden():
    resultado = combinar([{}], 0.5)
    assert [p.clase for p in resultado.prendas] == ["gorra", "cubrebocas", "mandil"]


def test_mejor_cuadro_es_donde_se_ven_mas_prendas():
    cuadros = [
        {"gorra": d(0.9)},
        {"gorra": d(0.8), "mandil": d(0.9, (5, 5, 50, 50))},
        {"mandil": d(0.7)},
    ]
    resultado = combinar(cuadros, 0.5)
    assert resultado.indice_mejor_cuadro == 1
    # La caja reportada es la del cuadro que se dibuja.
    assert prenda(resultado, "mandil").caja == [5, 5, 50, 50]


def test_sin_cuadros_es_error():
    with pytest.raises(ValueError):
        combinar([], 0.5)
