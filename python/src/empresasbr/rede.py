"""Toda consulta à internet passa por aqui.

O robô se identifica, espera entre duas consultas ao mesmo site e para de
consultar um site que recusou. Nada é gravado em disco: a mesma consulta feita
de novo na mesma sessão sai da memória, e some quando o Python fecha. Nos
testes, as respostas vêm de arquivos (variável EMPRESASBR_RESPOSTAS_GRAVADAS),
achados pelo indice.json da pasta, que liga cada endereço ao arquivo e ao status.
"""

from __future__ import annotations

import json
import os
import time
from dataclasses import dataclass, field
from pathlib import Path
from urllib.parse import urlsplit

import httpx

VERSAO = "0.1.0"
ROBO = f"empresasbr/{VERSAO} (+https://github.com/biuspoly/empresasbr)"
SEGUNDOS_ENTRE_CONSULTAS_AO_MESMO_SITE = {
    "minhareceita.org": 1.0,
    # O OpenCNPJ aceita 300 por minuto.
    "api.opencnpj.org": 0.5,
    # O CNPJ.ws público aceita 3 por minuto (cabeçalho x-ratelimit-limit).
    "publica.cnpj.ws": 20.0,
    "dadosabertos.compras.gov.br": 1.0,
    "certidoes-apf.apps.tcu.gov.br": 1.0,
    "www.gov.br": 1.0,
}
SEGUNDOS_DE_ESPERA_DA_RESPOSTA = 60
TENTATIVAS = 2
SEGUNDOS_ANTES_DE_TENTAR_DE_NOVO = 2
# Site que disse "chega" (HTTP 429 ou 403) fica sem consulta por este tempo.
SEGUNDOS_DE_PAUSA_DEPOIS_DE_RECUSA = 600
NOME_DO_INDICE = "indice.json"


class ErroDeConsulta(Exception):
    """O site respondeu com erro (ou não respondeu)."""


class RespostaNaoGravada(ErroDeConsulta):
    """Teste pediu um endereço que não está no indice.json das respostas gravadas."""


@dataclass
class Resposta:
    status: int
    texto: str
    cabecalhos: dict = field(default_factory=dict)

    def json(self):
        return json.loads(self.texto)


_respostas_desta_sessao: dict[str, Resposta] = {}
_ultima_consulta_por_site: dict[str, float] = {}
_site_pausado_ate: dict[str, float] = {}


def baixar(endereco: str, codificacao: str = "utf-8") -> Resposta:
    """A resposta do endereço. 200 e 404 voltam; o resto vira ErroDeConsulta.

    codificacao: como o site escreve o texto (a lista suja do Ministério do Trabalho vem em latin-1).
    """
    pasta_gravadas = os.environ.get("EMPRESASBR_RESPOSTAS_GRAVADAS", "")
    if pasta_gravadas:
        return _resposta_gravada(Path(pasta_gravadas), endereco, codificacao)

    if endereco in _respostas_desta_sessao:
        return _respostas_desta_sessao[endereco]

    site = urlsplit(endereco).netloc
    pausado_ate = _site_pausado_ate.get(site, 0)
    if time.monotonic() < pausado_ate:
        minutos = round((pausado_ate - time.monotonic()) / 60) or 1
        raise ErroDeConsulta(f"{site} recusou consultas há pouco; nova tentativa em {minutos} min")

    _esperar_a_vez_do_site(site)
    resposta = _consultar_com_nova_tentativa(endereco)
    if resposta.status_code in (403, 429):
        _site_pausado_ate[site] = time.monotonic() + SEGUNDOS_DE_PAUSA_DEPOIS_DE_RECUSA
    texto = resposta.content.decode(codificacao, errors="replace")
    return _guardar(endereco, Resposta(resposta.status_code, texto, dict(resposta.headers)))


def _guardar(endereco: str, resposta: Resposta) -> Resposta:
    site = urlsplit(endereco).netloc
    if resposta.status == 429:
        raise ErroDeConsulta(f"{site} pediu para parar (HTTP 429: limite de consultas)")
    if resposta.status == 403:
        raise ErroDeConsulta(f"{site} recusou a consulta (HTTP 403)")
    if resposta.status not in (200, 404):
        raise ErroDeConsulta(f"{site} respondeu HTTP {resposta.status}")
    _respostas_desta_sessao[endereco] = resposta
    return resposta


def _resposta_gravada(pasta: Path, endereco: str, codificacao: str) -> Resposta:
    indice = json.loads((pasta / NOME_DO_INDICE).read_text(encoding="utf-8"))
    gravada = indice.get(endereco)
    if gravada is None:
        raise RespostaNaoGravada(f"Resposta não gravada para {endereco}")
    texto = ""
    if gravada.get("arquivo"):
        texto = (pasta / gravada["arquivo"]).read_bytes().decode(codificacao)
    status = gravada.get("status", 200)
    site = urlsplit(endereco).netloc
    if status not in (200, 404):
        raise ErroDeConsulta(f"{site} respondeu HTTP {status}")
    return Resposta(status, texto)


def _consultar_com_nova_tentativa(endereco: str) -> httpx.Response:
    """Erro do lado do servidor (5xx) ou sem resposta: tenta mais uma vez, 2 s depois."""
    for tentativa in range(1, TENTATIVAS + 1):
        try:
            resposta = httpx.get(endereco, headers={"User-Agent": ROBO},
                                 timeout=SEGUNDOS_DE_ESPERA_DA_RESPOSTA, follow_redirects=True)
        except httpx.HTTPError as erro:
            if tentativa == TENTATIVAS:
                raise ErroDeConsulta(f"Sem resposta de {urlsplit(endereco).netloc}: {erro}") from erro
        else:
            if resposta.status_code < 500 or tentativa == TENTATIVAS:
                return resposta
        time.sleep(SEGUNDOS_ANTES_DE_TENTAR_DE_NOVO)
    raise AssertionError("inalcançável")


def _esperar_a_vez_do_site(site: str) -> None:
    intervalo = SEGUNDOS_ENTRE_CONSULTAS_AO_MESMO_SITE.get(site, 0)
    ultima = _ultima_consulta_por_site.get(site)
    if ultima is not None:
        falta = intervalo - (time.monotonic() - ultima)
        if falta > 0:
            time.sleep(falta)
    _ultima_consulta_por_site[site] = time.monotonic()
