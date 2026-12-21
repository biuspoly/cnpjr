"""empresa(): tudo o que se acha de graça pelo CNPJ, numa resposta só.

Cada parte é consultada por conta própria. Se uma fonte cai, aquela parte
vem vazia, com o motivo em `erros`, e as outras partes vêm normalmente.
"""

from __future__ import annotations

from dataclasses import dataclass, field
from datetime import date, timedelta

from .cadastro import Atividade, Cadastro, RegimeTributario, Socio, consultar_cadastro
from .cnpj import cnpj_limpo, cnpj_valido
from .governo import Fornecedor, Licitacao, consultar_fornecedor, consultar_licitacoes
from .inscricoes import InscricaoEstadual, consultar_inscricoes
from .sancoes import FONTE_LISTA_SUJA, FONTE_TCU, Sancao, consultar_lista_suja, consultar_sancoes_tcu

PARTES = ("cadastro", "inscricoes", "governo", "sancoes")
DIAS_DE_LICITACOES_POR_PADRAO = 365


@dataclass
class Empresa:
    cnpj: str
    cadastro: Cadastro | None = None
    socios: list[Socio] = field(default_factory=list)
    atividades: list[Atividade] = field(default_factory=list)
    regime_tributario: list[RegimeTributario] = field(default_factory=list)
    inscricoes_estaduais: list[InscricaoEstadual] = field(default_factory=list)
    governo: Fornecedor | None = None
    licitacoes: list[Licitacao] = field(default_factory=list)
    sancoes: list[Sancao] = field(default_factory=list)
    fontes: list[str] = field(default_factory=list)
    erros: dict[str, str] = field(default_factory=dict)
    avisos: list[str] = field(default_factory=list)


def empresa(cnpj: str, partes=PARTES, licitacoes_desde: date | None = None,
            licitacoes_ate: date | None = None) -> Empresa:
    """Cadastro, sócios, atividades, inscrições estaduais, vendas ao governo e sanções de um CNPJ.

    partes: quais consultas fazer, entre "cadastro", "inscricoes", "governo" e "sancoes".
    licitacoes_desde / licitacoes_ate: período das licitações ganhas (padrão: o último ano).
    """
    if not cnpj_valido(cnpj):
        raise ValueError(f"CNPJ inválido: {cnpj!r}")
    partes = [partes] if isinstance(partes, str) else list(partes)
    desconhecidas = [parte for parte in partes if parte not in PARTES]
    if desconhecidas:
        raise ValueError(f"Parte desconhecida: {', '.join(desconhecidas)}. Use: {', '.join(PARTES)}")
    licitacoes_ate = licitacoes_ate or date.today()
    licitacoes_desde = licitacoes_desde or licitacoes_ate - timedelta(days=DIAS_DE_LICITACOES_POR_PADRAO)
    if licitacoes_desde > licitacoes_ate:
        raise ValueError("licitacoes_desde é depois de licitacoes_ate")

    resposta = Empresa(cnpj=cnpj_limpo(cnpj))

    if "cadastro" in partes:
        try:
            cadastro = consultar_cadastro(resposta.cnpj, resposta.avisos)
        except Exception as erro:  # noqa: BLE001 - uma parte que quebra não derruba as outras
            resposta.erros["cadastro"] = str(erro)
        else:
            if cadastro is not None:
                resposta.cadastro = cadastro.cadastro
                resposta.socios = cadastro.socios
                resposta.atividades = cadastro.atividades
                resposta.regime_tributario = cadastro.regime_tributario
                _anotar_fonte(resposta, cadastro.cadastro.fonte)

    if "inscricoes" in partes:
        try:
            resposta.inscricoes_estaduais = consultar_inscricoes(resposta.cnpj, resposta.avisos)
        except Exception as erro:  # noqa: BLE001 - uma parte que quebra não derruba as outras
            resposta.erros["inscricoes"] = str(erro)
        else:
            _anotar_fonte(resposta, "CNPJ.ws")

    if "governo" in partes:
        try:
            resposta.governo = consultar_fornecedor(resposta.cnpj, resposta.avisos)
            resposta.licitacoes = consultar_licitacoes(resposta.cnpj, licitacoes_desde, licitacoes_ate,
                                                       resposta.avisos)
        except Exception as erro:  # noqa: BLE001 - uma parte que quebra não derruba as outras
            resposta.erros["governo"] = str(erro)
        else:
            _anotar_fonte(resposta, "Compras.gov.br")

    if "sancoes" in partes:
        # As duas fontes são independentes: se uma cai, a outra ainda vem.
        falhas = []
        try:
            resposta.sancoes.extend(consultar_sancoes_tcu(resposta.cnpj, resposta.avisos))
        except Exception as erro:  # noqa: BLE001 - uma fonte que quebra não derruba a outra
            falhas.append(f"{FONTE_TCU}: {erro}")
        else:
            _anotar_fonte(resposta, FONTE_TCU)
        try:
            resposta.sancoes.extend(consultar_lista_suja(resposta.cnpj))
        except Exception as erro:  # noqa: BLE001 - uma fonte que quebra não derruba a outra
            falhas.append(f"{FONTE_LISTA_SUJA}: {erro}")
        else:
            _anotar_fonte(resposta, FONTE_LISTA_SUJA)
        if falhas:
            resposta.erros["sancoes"] = "; ".join(falhas)

    return resposta


def _anotar_fonte(resposta: Empresa, fonte: str) -> None:
    if fonte not in resposta.fontes:
        resposta.fontes.append(fonte)
