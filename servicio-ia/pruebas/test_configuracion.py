from app.configuracion import CARPETA_SERVICIO, Configuracion


def test_el_env_de_ejemplo_se_puede_usar_tal_cual(tmp_path):
    """La guia dice "copie .env.ejemplo como .env": con eso el servicio debe arrancar."""
    env = tmp_path / ".env"
    env.write_text((CARPETA_SERVICIO / ".env.ejemplo").read_text(encoding="utf-8"), encoding="utf-8")
    config = Configuracion(_env_file=env)
    assert config.modo_simulado is True
    assert config.semilla_simulado is None
    assert config.version_modelo == ""


def test_semilla_vacia_es_al_azar_y_con_numero_se_fija():
    assert Configuracion(_env_file=None, semilla_simulado="").semilla_simulado is None
    assert Configuracion(_env_file=None, semilla_simulado="7").semilla_simulado == 7
