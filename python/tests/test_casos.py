"""Os casos de casos/*.json: os mesmos que o pacote em R confere."""

from datetime import date

import pytest
from conftest import ler_casos

from empresasbr import cnpj_formatar, cnpj_valido, empresa


@pytest.mark.parametrize("caso", ler_casos("cnpj.json"), ids=lambda caso: repr(caso["cnpj"]))
def test_cnpj(caso):
    assert cnpj_valido(caso["cnpj"]) == caso["valido"]
    assert cnpj_formatar(caso["cnpj"]) == caso["formatado"]


def como_no_json(valor):
    return valor.isoformat() if isinstance(valor, date) else valor


def campos(objeto, esperado: dict) -> dict:
    return {campo: como_no_json(getattr(objeto, campo)) for campo in esperado}


def linhas(objetos: list, esperadas: list[dict]) -> list[dict]:
    assert len(objetos) == len(esperadas)
    return [campos(objeto, esperada) for objeto, esperada in zip(objetos, esperadas)]


@pytest.mark.parametrize("caso", ler_casos("empresa.json"), ids=lambda caso: caso["descricao"])
def test_empresa(caso):
    resultado = empresa(caso["cnpj"], partes=caso["partes"],
                        licitacoes_desde=date.fromisoformat(caso["licitacoes_desde"]),
                        licitacoes_ate=date.fromisoformat(caso["licitacoes_ate"]))

    if caso["cadastro"] is None:
        assert resultado.cadastro is None
    else:
        assert campos(resultado.cadastro, caso["cadastro"]) == caso["cadastro"]
    if caso["governo"] is None:
        assert resultado.governo is None
    else:
        assert campos(resultado.governo, caso["governo"]) == caso["governo"]

    for parte in ["socios", "atividades", "regime_tributario", "inscricoes_estaduais", "licitacoes", "sancoes"]:
        assert linhas(getattr(resultado, parte), caso[parte]) == caso[parte], parte

    assert resultado.fontes == caso["fontes"]
    assert sorted(resultado.erros) == sorted(caso["erros"])
    todos_os_erros = " | ".join(resultado.erros.values())
    for trecho in caso.get("erro_contem", []):
        assert trecho in todos_os_erros
    todos_os_avisos = " | ".join(resultado.avisos)
    for trecho in caso["aviso_contem"]:
        assert trecho in todos_os_avisos
    assert len(resultado.avisos) == caso["quantidade_de_avisos"], resultado.avisos
