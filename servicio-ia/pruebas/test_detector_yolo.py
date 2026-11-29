"""
Pruebas del modo real (ultralytics) sin tener todavia el best.pt entrenado.

Se fabrica un modelo YOLO de verdad con las tres clases pero con pesos al azar: no sabe
detectar nada, pero sirve para probar todo el camino real (cargar el .pt, validar clases,
correr predict, leer las cajas y responder por el API).
"""

from pathlib import Path

import pytest
from fastapi.testclient import TestClient
from PIL import Image

from app.configuracion import Configuracion
from app.detector_yolo import DetectorYolo, ErrorModelo
from app.main import crear_app
from conftest import archivos

torch = pytest.importorskip("torch")
pytest.importorskip("ultralytics")


def fabricar_pesos(ruta: Path, nombres: dict[int, str]) -> Path:
    from ultralytics.nn.tasks import DetectionModel

    modelo = DetectionModel("yolo11n.yaml", nc=len(nombres), verbose=False)
    modelo.names = nombres
    torch.save({"model": modelo, "train_args": {}, "date": None, "version": "prueba"}, ruta)
    return ruta


@pytest.fixture(scope="module")
def pesos_prueba(tmp_path_factory) -> Path:
    ruta = tmp_path_factory.mktemp("pesos") / "best.pt"
    return fabricar_pesos(ruta, {0: "gorra", 1: "cubrebocas", 2: "mandil"})


def test_carga_y_detecta(pesos_prueba):
    detector = DetectorYolo(pesos_prueba)
    assert detector.version.startswith("best-")

    cuadros = detector.detectar_cuadros([Image.new("RGB", (640, 480), "gray")] * 3)
    assert len(cuadros) == 3
    for cuadro in cuadros:
        for clase, det in cuadro.items():
            assert clase in ("gorra", "cubrebocas", "mandil")
            assert 0 <= det.confianza <= 1
            assert len(det.caja) == 4


def test_version_indicada(pesos_prueba):
    assert DetectorYolo(pesos_prueba, "v1.0").version == "v1.0"


def test_archivo_inexistente(tmp_path):
    with pytest.raises(ErrorModelo, match="No existe"):
        DetectorYolo(tmp_path / "no-hay.pt")


def test_archivo_que_no_es_modelo(tmp_path):
    ruta = tmp_path / "roto.pt"
    ruta.write_bytes(b"esto no es un modelo")
    with pytest.raises(ErrorModelo, match="No se pudo cargar"):
        DetectorYolo(ruta)


def test_clases_equivocadas(tmp_path):
    ruta = fabricar_pesos(tmp_path / "otro.pt", {0: "gorra", 1: "guantes"})
    with pytest.raises(ErrorModelo, match="se esperaban exactamente"):
        DetectorYolo(ruta)


def test_mejor_caja_por_clase():
    """Con varias cajas de la misma prenda en un cuadro, se queda la de mas confianza."""

    class Cajas:
        cls = torch.tensor([0.0, 0.0, 2.0])
        conf = torch.tensor([0.40, 0.90, 0.70])
        xyxy = torch.tensor([[1.0, 1.0, 5.0, 5.0], [10.2, 20.6, 30.0, 40.0], [0.0, 50.0, 60.0, 90.0]])

    class Resultado:
        boxes = Cajas()

    detector = DetectorYolo.__new__(DetectorYolo)  # sin cargar pesos
    detector.nombres = {0: "gorra", 1: "cubrebocas", 2: "mandil"}
    cuadro = detector._mejor_por_clase(Resultado())

    assert set(cuadro) == {"gorra", "mandil"}
    assert cuadro["gorra"].confianza == pytest.approx(0.9)
    assert cuadro["gorra"].caja == [10, 21, 30, 40]


def test_api_en_modo_real(pesos_prueba):
    config = Configuracion(_env_file=None, modo_simulado=False, ruta_modelo=pesos_prueba, version_modelo="prueba")
    with TestClient(crear_app(config)) as cliente:
        salud = cliente.get("/salud").json()
        assert salud["modo_simulado"] is False
        assert salud["modelo_cargado"] is True
        assert salud["version_modelo"] == "prueba"

        r = cliente.post("/detectar", files=archivos(3))
        assert r.status_code == 200
        cuerpo = r.json()
        assert cuerpo["cuadros_evaluados"] == 3
        assert [x["clase"] for x in cuerpo["detecciones"]] == ["gorra", "cubrebocas", "mandil"]


def test_api_sin_pesos_avisa_y_responde_503(tmp_path):
    config = Configuracion(_env_file=None, modo_simulado=False, ruta_modelo=tmp_path / "best.pt")
    with TestClient(crear_app(config)) as cliente:
        salud = cliente.get("/salud").json()
        assert salud["estado"] == "error"
        assert salud["modelo_cargado"] is False
        assert "No existe el archivo de pesos" in salud["error"]
        assert cliente.post("/detectar", files=archivos(1)).status_code == 503
