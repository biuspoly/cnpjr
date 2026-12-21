"""Inscrições estaduais, pelo CNPJ.ws público (3 consultas por minuto)."""

from __future__ import annotations

from dataclasses import dataclass
from datetime import date

from .limpeza import data_ou_nada, texto_ou_nada
from .rede import baixar

ENDERECO_CNPJ_WS = "https://publica.cnpj.ws/cnpj/{cnpj}"


@dataclass
class InscricaoEstadual:
    uf: str | None
    inscricao: str | None
    ativa: bool | None
    atualizado_em: date | None
    fonte: str


def consultar_inscricoes(cnpj: str, avisos: list[str]) -> list[InscricaoEstadual]:
    resposta = baixar(ENDERECO_CNPJ_WS.format(cnpj=cnpj))
    if resposta.status == 404:
        avisos.append("CNPJ não encontrado no CNPJ.ws: inscrições estaduais ficaram vazias")
        return []
    estabelecimento = resposta.json().get("estabelecimento") or {}
    return [
        InscricaoEstadual(
            uf=texto_ou_nada((inscricao.get("estado") or {}).get("sigla")),
            inscricao=texto_ou_nada(inscricao.get("inscricao_estadual")),
            ativa=inscricao.get("ativo"),
            atualizado_em=data_ou_nada(inscricao.get("atualizado_em")),
            fonte="CNPJ.ws",
        )
        for inscricao in estabelecimento.get("inscricoes_estaduais") or []
    ]
