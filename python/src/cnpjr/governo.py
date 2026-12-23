"""Compras do governo federal (Compras.gov.br, dados abertos).

Duas consultas: o cadastro de fornecedor (SICAF) e os itens que a empresa
ganhou em licitações da Lei 14.133 publicadas no PNCP. Licitações da lei
antiga (8.666) não entram: essa consulta não aceita filtrar pelo fornecedor.
"""

from __future__ import annotations

from dataclasses import dataclass
from datetime import date

from .cnpj import cnpj_limpo
from .limpeza import data_ou_nada, texto_ou_nada
from .rede import baixar

ENDERECO_COMPRAS = "https://dadosabertos.compras.gov.br"
ENDERECO_FORNECEDOR = ENDERECO_COMPRAS + "/modulo-fornecedor/1_consultarFornecedor?pagina=1&cnpj={cnpj}&ativo=true"
ENDERECO_LICITACOES = (
    ENDERECO_COMPRAS + "/modulo-contratacoes/3_consultarResultadoItensContratacoes_PNCP_14133"
    "?pagina={pagina}&tamanhoPagina={tamanho}&niFornecedor={cnpj}"
    "&dataResultadoPncpInicial={desde}&dataResultadoPncpFinal={ate}"
)
LICITACOES_POR_PAGINA = 500
PAGINAS_MAXIMAS_DE_LICITACOES = 10
FONTE = "Compras.gov.br"


@dataclass
class Fornecedor:
    habilitado: bool | None
    porte: str | None
    linhas_fornecimento: str | None
    fonte: str


@dataclass
class Licitacao:
    data_resultado: date | None
    orgao_cnpj: str | None
    uf_orgao: str | None
    contratacao_pncp: str | None
    item: int | None
    quantidade: float | None
    valor_unitario: float | None
    valor_total: float | None
    situacao: str | None
    fonte: str


def consultar_fornecedor(cnpj: str, avisos: list[str]) -> Fornecedor | None:
    resposta = baixar(ENDERECO_FORNECEDOR.format(cnpj=cnpj))
    resultado = resposta.json().get("resultado") if resposta.status == 200 else None
    if not resultado:
        avisos.append("Não está no cadastro de fornecedores ativos do governo federal (Compras.gov.br)")
        return None
    fornecedor = resultado[0]
    linhas = [texto_ou_nada(linha.get("descricao")) for linha in fornecedor.get("linhasFornecimento") or []]
    linhas = [linha for linha in linhas if linha]
    habilitacao = texto_ou_nada(fornecedor.get("statusHabilitacaoGeral"))
    return Fornecedor(
        habilitado=None if habilitacao is None else habilitacao.lower() == "sim",
        porte=texto_ou_nada(fornecedor.get("porteEmpresaNome")),
        linhas_fornecimento="; ".join(linhas) or None,
        fonte=FONTE,
    )


def consultar_licitacoes(cnpj: str, desde: date, ate: date, avisos: list[str]) -> list[Licitacao]:
    licitacoes = []
    for pagina in range(1, PAGINAS_MAXIMAS_DE_LICITACOES + 1):
        endereco = ENDERECO_LICITACOES.format(pagina=pagina, tamanho=LICITACOES_POR_PAGINA, cnpj=cnpj,
                                              desde=desde.isoformat(), ate=ate.isoformat())
        resposta = baixar(endereco)
        if resposta.status == 404:
            break
        dados = resposta.json()
        licitacoes.extend(_licitacao(item) for item in dados.get("resultado") or [])
        if not dados.get("paginasRestantes"):
            break
        if pagina == PAGINAS_MAXIMAS_DE_LICITACOES:
            avisos.append(f"Licitações cortadas em {len(licitacoes)} itens "
                          f"(há mais {dados['paginasRestantes']} páginas): diminua o período")
    return licitacoes


def _licitacao(item: dict) -> Licitacao:
    return Licitacao(
        data_resultado=data_ou_nada(item.get("dataResultadoPncp")),
        orgao_cnpj=cnpj_limpo(texto_ou_nada(item.get("orgaoEntidadeCnpj"))) or None,
        uf_orgao=texto_ou_nada(item.get("unidadeOrgaoUfSigla")),
        contratacao_pncp=texto_ou_nada(item.get("idContratacaoPNCP")),
        item=item.get("numeroItemPncp"),
        quantidade=_numero(item.get("quantidadeHomologada")),
        valor_unitario=_numero(item.get("valorUnitarioHomologado")),
        valor_total=_numero(item.get("valorTotalHomologado")),
        situacao=texto_ou_nada(item.get("situacaoCompraItemResultadoNome")),
        fonte=FONTE,
    )


def _numero(valor) -> float | None:
    return None if valor is None else float(valor)
