"""Detalhes só do Python (os casos em comum ficam em test_casos.py)."""

from datetime import date

import pytest

from empresasbr import cnpj_formatar, cnpj_gerar, cnpj_valido, empresa, sancoes
from empresasbr.cnpj import completar_digitos
from empresasbr.limpeza import numero_brasileiro
from empresasbr.rede import ErroDeConsulta, Resposta, RespostaNaoGravada


def test_listas():
    assert cnpj_valido(["00000000000191", "x"]) == [True, False]
    assert cnpj_formatar(["00000000000191", "x"]) == ["00.000.000/0001-91", None]


def test_cnpj_gerado_e_valido_e_de_matriz():
    um = cnpj_gerar()
    assert isinstance(um, str)
    assert cnpj_valido(um)
    gerados = cnpj_gerar(50)
    assert len(gerados) == 50
    assert all(cnpj_valido(gerados))
    assert all(cnpj[8:12] == "0001" and cnpj.isdigit() for cnpj in gerados)


def test_cnpj_gerado_alfanumerico():
    gerados = cnpj_gerar(50, alfanumerico=True)
    assert all(cnpj_valido(gerados))
    assert any(not cnpj[:8].isdigit() for cnpj in gerados)


def test_completar_digitos_bate_com_o_exemplo_da_receita():
    assert completar_digitos("12ABC34501DE") == "12ABC34501DE35"


def test_numero_brasileiro():
    assert numero_brasileiro("1.234,56") == 1234.56
    assert numero_brasileiro(10) == 10.0
    assert numero_brasileiro("") is None


def test_cnpj_invalido_para_antes_da_internet():
    with pytest.raises(ValueError, match="CNPJ inválido"):
        empresa("00000000000192")


def test_parte_desconhecida():
    with pytest.raises(ValueError, match="Parte desconhecida"):
        empresa("ZZZZZZZZ000191", partes=["cadastro", "dividas"])


def test_periodo_invertido():
    with pytest.raises(ValueError, match="depois"):
        empresa("ZZZZZZZZ000191", licitacoes_desde=date(2026, 12, 1), licitacoes_ate=date(2026, 1, 1))


def test_uma_parte_so():
    resultado = empresa("ZZZZZZZZ000191", partes="inscricoes")
    assert resultado.cadastro is None
    assert len(resultado.inscricoes_estaduais) == 2
    assert resultado.fontes == ["CNPJ.ws"]


def test_lista_suja_com_ponto_e_virgula_a_mais_vem_como_esta(monkeypatch):
    texto = ("ID;Ano da ação;UF;Empregador;CNPJ/CPF;Estabelecimento;Trabalhadores;CNAE;Decisão;Inclusão\r\n"
             "1;2024;SP;ZZ LTDA;ZZ.ZZZ.ZZZ/0001-91;RUA A; FUNDOS;2;0111-3/01;01/02/2025;06/10/2025\r\n")
    monkeypatch.setattr(sancoes, "baixar", lambda endereco, codificacao: Resposta(200, texto))
    [linha] = sancoes.consultar_lista_suja("ZZZZZZZZ000191")
    assert linha.situacao == "Consta"
    assert "RUA A; FUNDOS" in linha.detalhe


def test_lista_suja_que_mudou_de_formato_vira_erro(monkeypatch):
    monkeypatch.setattr(sancoes, "baixar", lambda endereco, codificacao: Resposta(200, "ID;Nome;Documento\r\n"))
    with pytest.raises(ErroDeConsulta, match="mudou de formato"):
        sancoes.consultar_lista_suja("ZZZZZZZZ000191")


def test_endereco_nao_gravado_vira_erro_da_parte():
    # O período padrão (último ano a partir de hoje) não está gravado: a parte governo falha sozinha.
    resultado = empresa("ZZZZZZZZ000191", partes=["inscricoes", "governo"])
    assert "governo" in resultado.erros
    assert len(resultado.inscricoes_estaduais) == 2
    assert issubclass(RespostaNaoGravada, Exception)
