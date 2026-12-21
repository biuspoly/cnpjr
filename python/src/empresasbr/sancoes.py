"""Sanções pelo CNPJ: listas do governo de quem foi punido ou proibido de contratar.

Duas fontes, cada uma por conta própria (se uma cair, a outra vem):
- TCU, Consulta Consolidada de Pessoa Jurídica (API pública, sem chave): licitantes
  inidôneos do TCU, CEIS e CNEP da CGU e improbidade administrativa do CNJ (CNIA).
  O TCU consulta cada lista na hora.
- Ministério do Trabalho, Cadastro de Empregadores (a "lista suja" do trabalho
  escravo): um arquivo pequeno, atualizado duas vezes por ano. A busca é pela
  raiz do CNPJ, porque a lista traz o estabelecimento fiscalizado, que pode ser
  uma filial.

Cada lista vira uma linha: "Nada consta", "Consta" ou None quando o sistema
daquela lista estava fora do ar (com aviso).
"""

from __future__ import annotations

from dataclasses import dataclass

from .cnpj import cnpj_formatar
from .limpeza import texto_ou_nada
from .rede import ErroDeConsulta, baixar

ENDERECO_TCU = "https://certidoes-apf.apps.tcu.gov.br/api/rest/publico/certidoes/{cnpj}?seEmitirPDF=false"
ENDERECO_LISTA_SUJA = ("https://www.gov.br/trabalho-e-emprego/pt-br/assuntos/inspecao-do-trabalho/"
                       "areas-de-atuacao/cadastro_de_empregadores.csv")
FONTE_TCU = "TCU"
FONTE_LISTA_SUJA = "Ministério do Trabalho"
NADA_CONSTA = "Nada consta"
CONSTA = "Consta"
# Tipo que o TCU devolve -> nome da lista e órgão dono dela.
LISTAS_DO_TCU = {
    "Inidôneos": ("Licitantes inidôneos (TCU)", "TCU"),
    "CEIS": ("Empresas inidôneas e suspensas (CEIS)", "CGU"),
    "CNEP": ("Empresas punidas (CNEP)", "CGU"),
    "CNIA": ("Improbidade administrativa (CNIA)", "CNJ"),
}
SITUACOES_DO_TCU = {"NADA_CONSTA": NADA_CONSTA, "CONSTA": CONSTA}
SISTEMA_FORA_DO_AR_NO_TCU = "SISTEMA_INDISPONIVEL"
LISTA_SUJA = "Trabalho escravo (lista suja)"
CODIFICACAO_DA_LISTA_SUJA = "latin-1"
# Começo do nome de cada coluna usada (os nomes completos têm acento).
COLUNAS_DA_LISTA_SUJA = {
    "empregador": "Empregador",
    "documento": "CNPJ",
    "estabelecimento": "Estabelecimento",
    "ano": "Ano da a",
    "trabalhadores": "Trabalhadores",
    "decisao": "Decis",
    "inclusao": "Inclus",
}


@dataclass
class Sancao:
    lista: str
    orgao: str
    situacao: str | None
    detalhe: str | None
    fonte: str


def consultar_sancoes_tcu(cnpj: str, avisos: list[str]) -> list[Sancao]:
    resposta = baixar(ENDERECO_TCU.format(cnpj=cnpj))
    if resposta.status == 404:
        raise ErroDeConsulta("o TCU não achou o CNPJ")
    certidoes = resposta.json().get("certidoes") or []
    if not certidoes:
        raise ErroDeConsulta("o TCU não devolveu nenhuma lista")
    return [_da_certidao_do_tcu(certidao, avisos) for certidao in certidoes]


def _da_certidao_do_tcu(certidao: dict, avisos: list[str]) -> Sancao:
    tipo = texto_ou_nada(certidao.get("tipo")) or ""
    lista, orgao = LISTAS_DO_TCU.get(
        tipo, (texto_ou_nada(certidao.get("descricao")) or tipo, texto_ou_nada(certidao.get("emissor")) or "TCU")
    )
    codigo = texto_ou_nada(certidao.get("situacao")) or ""
    situacao = SITUACOES_DO_TCU.get(codigo)
    if codigo == SISTEMA_FORA_DO_AR_NO_TCU:
        avisos.append(f"{lista}: o sistema do {orgao} estava fora do ar na consulta do TCU")
    elif situacao is None and codigo:
        situacao = codigo.replace("_", " ").capitalize()
    detalhe = texto_ou_nada(certidao.get("observacao"))
    if situacao == CONSTA and detalhe is None:
        detalhe = texto_ou_nada(certidao.get("linkConsultaManual"))
    return Sancao(lista, orgao, situacao, detalhe, FONTE_TCU)


def consultar_lista_suja(cnpj: str) -> list[Sancao]:
    resposta = baixar(ENDERECO_LISTA_SUJA, CODIFICACAO_DA_LISTA_SUJA)
    if resposta.status == 404:
        raise ErroDeConsulta("a lista suja não está mais no endereço de sempre do Ministério do Trabalho")
    linhas = resposta.texto.splitlines()
    cabecalho = linhas[0].lstrip("\ufeff").split(";") if linhas else []
    posicoes = _posicoes_das_colunas(cabecalho)
    # "ZZ.ZZZ.ZZZ/": a raiz do CNPJ, do jeito que a lista escreve.
    raiz = cnpj_formatar(cnpj)[:10] + "/"
    achadas = []
    for linha in linhas[1:]:
        if raiz not in linha:
            continue
        campos = linha.split(";")
        if len(campos) != len(cabecalho):
            # Um ";" dentro de um nome ou endereço desalinha as colunas: mostra a linha como veio.
            achadas.append(Sancao(LISTA_SUJA, FONTE_LISTA_SUJA, CONSTA, texto_ou_nada(linha), FONTE_LISTA_SUJA))
            continue
        if not campos[posicoes["documento"]].strip().startswith(raiz):
            continue
        achadas.append(Sancao(LISTA_SUJA, FONTE_LISTA_SUJA, CONSTA, _detalhe_da_lista_suja(campos, posicoes),
                              FONTE_LISTA_SUJA))
    if not achadas:
        return [Sancao(LISTA_SUJA, FONTE_LISTA_SUJA, NADA_CONSTA, None, FONTE_LISTA_SUJA)]
    return achadas


def _posicoes_das_colunas(cabecalho: list[str]) -> dict[str, int]:
    posicoes = {}
    for nome, comeco in COLUNAS_DA_LISTA_SUJA.items():
        achou = [posicao for posicao, coluna in enumerate(cabecalho) if coluna.strip().startswith(comeco)]
        if not achou:
            raise ErroDeConsulta(f"a lista suja mudou de formato (sumiu a coluna {comeco}...)")
        posicoes[nome] = achou[0]
    return posicoes


def _detalhe_da_lista_suja(campos: list[str], posicoes: dict[str, int]) -> str:
    def campo(nome: str) -> str:
        return texto_ou_nada(campos[posicoes[nome]]) or "-"

    return (f"{campo('empregador')}, CNPJ {campo('documento')}; {campo('estabelecimento')}; "
            f"ação fiscal de {campo('ano')}, {campo('trabalhadores')} trabalhadores; "
            f"decisão em {campo('decisao')}; no cadastro: {campo('inclusao')}")
