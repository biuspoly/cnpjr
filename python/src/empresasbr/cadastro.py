"""Cadastro da Receita Federal: Minha Receita primeiro, OpenCNPJ se ela falhar.

As duas leem o mesmo arquivo público que a Receita solta todo mês (dados
abertos do CNPJ), então a resposta é a mesma, só muda o formato. O que sai
daqui já vem no formato do empresasbr, qualquer que seja a fonte.
"""

from __future__ import annotations

from dataclasses import dataclass
from datetime import date

from .limpeza import codigo_da_atividade, data_ou_nada, numero_brasileiro, so_digitos, texto_ou_nada
from .rede import ErroDeConsulta, baixar

ENDERECO_MINHA_RECEITA = "https://minhareceita.org/{cnpj}"
ENDERECO_OPENCNPJ = "https://api.opencnpj.org/{cnpj}"
TIPO_DO_SOCIO_NA_MINHA_RECEITA = {1: "Pessoa Jurídica", 2: "Pessoa Física", 3: "Estrangeiro"}


@dataclass
class Cadastro:
    cnpj: str
    razao_social: str | None
    nome_fantasia: str | None
    matriz_ou_filial: str | None
    situacao: str | None
    data_situacao: date | None
    motivo_situacao: str | None
    situacao_especial: str | None
    data_situacao_especial: date | None
    data_abertura: date | None
    natureza_juridica: str | None
    porte: str | None
    capital_social: float | None
    atividade_principal: str | None
    atividade_principal_descricao: str | None
    tipo_logradouro: str | None
    logradouro: str | None
    numero: str | None
    complemento: str | None
    bairro: str | None
    municipio: str | None
    codigo_ibge: str | None
    uf: str | None
    cep: str | None
    telefone: str | None
    email: str | None
    simples: bool | None
    data_opcao_simples: date | None
    data_exclusao_simples: date | None
    mei: bool | None
    data_opcao_mei: date | None
    data_exclusao_mei: date | None
    fonte: str


@dataclass
class Socio:
    nome: str | None
    tipo: str | None
    qualificacao: str | None
    data_entrada: date | None
    faixa_etaria: str | None
    documento: str | None
    fonte: str


@dataclass
class Atividade:
    codigo: str
    descricao: str | None
    principal: bool
    fonte: str


@dataclass
class RegimeTributario:
    ano: int
    forma: str | None
    fonte: str


@dataclass
class ResultadoDoCadastro:
    cadastro: Cadastro | None
    socios: list[Socio]
    atividades: list[Atividade]
    regime_tributario: list[RegimeTributario]


def consultar_cadastro(cnpj: str, avisos: list[str]) -> ResultadoDoCadastro | None:
    """None quando nenhuma das duas fontes conhece o CNPJ. Erro quando as duas falharam."""
    try:
        resposta = baixar(ENDERECO_MINHA_RECEITA.format(cnpj=cnpj))
    except ErroDeConsulta as erro_minha_receita:
        return _pelo_opencnpj(cnpj, avisos, f"Minha Receita falhou ({erro_minha_receita})")
    if resposta.status == 404:
        return _pelo_opencnpj(cnpj, avisos, "CNPJ não encontrado no Minha Receita")
    return _da_minha_receita(resposta.json())


def _pelo_opencnpj(cnpj: str, avisos: list[str], o_que_houve_na_minha_receita: str) -> ResultadoDoCadastro | None:
    minha_receita_disse_404 = "não encontrado" in o_que_houve_na_minha_receita
    try:
        resposta = baixar(ENDERECO_OPENCNPJ.format(cnpj=cnpj))
    except ErroDeConsulta as erro:
        if minha_receita_disse_404:
            avisos.append(f"{o_que_houve_na_minha_receita}; o OpenCNPJ falhou ({erro})")
            return None
        raise RuntimeError(f"{o_que_houve_na_minha_receita}; o OpenCNPJ também falhou ({erro})") from erro
    if resposta.status == 404:
        if minha_receita_disse_404:
            avisos.append("CNPJ não encontrado no cadastro da Receita (Minha Receita e OpenCNPJ)")
        else:
            avisos.append(f"{o_que_houve_na_minha_receita}; CNPJ não encontrado no OpenCNPJ")
        return None
    avisos.append(f"{o_que_houve_na_minha_receita}; cadastro veio do OpenCNPJ")
    avisos.append("Regime tributário e código IBGE só vêm do Minha Receita: ficaram vazios")
    return _do_opencnpj(resposta.json())


def _da_minha_receita(dados: dict) -> ResultadoDoCadastro:
    fonte = "Minha Receita"
    cadastro = Cadastro(
        cnpj=dados["cnpj"],
        razao_social=texto_ou_nada(dados.get("razao_social")),
        nome_fantasia=texto_ou_nada(dados.get("nome_fantasia")),
        matriz_ou_filial=_primeira_maiuscula(dados.get("descricao_identificador_matriz_filial")),
        situacao=_primeira_maiuscula(dados.get("descricao_situacao_cadastral")),
        data_situacao=data_ou_nada(dados.get("data_situacao_cadastral")),
        motivo_situacao=texto_ou_nada(dados.get("descricao_motivo_situacao_cadastral")),
        situacao_especial=texto_ou_nada(dados.get("situacao_especial")),
        data_situacao_especial=data_ou_nada(dados.get("data_situacao_especial")),
        data_abertura=data_ou_nada(dados.get("data_inicio_atividade")),
        natureza_juridica=texto_ou_nada(dados.get("natureza_juridica")),
        porte=porte_padronizado(dados.get("porte")),
        capital_social=numero_brasileiro(dados.get("capital_social")),
        atividade_principal=codigo_da_atividade(dados.get("cnae_fiscal")),
        atividade_principal_descricao=texto_ou_nada(dados.get("cnae_fiscal_descricao")),
        tipo_logradouro=texto_ou_nada(dados.get("descricao_tipo_de_logradouro")),
        logradouro=texto_ou_nada(dados.get("logradouro")),
        numero=texto_ou_nada(dados.get("numero")),
        complemento=texto_ou_nada(dados.get("complemento")),
        bairro=texto_ou_nada(dados.get("bairro")),
        municipio=texto_ou_nada(dados.get("municipio")),
        codigo_ibge=so_digitos(dados.get("codigo_municipio_ibge")),
        uf=texto_ou_nada(dados.get("uf")),
        cep=so_digitos(dados.get("cep")),
        telefone=so_digitos(dados.get("ddd_telefone_1")),
        email=_email(dados.get("email")),
        simples=dados.get("opcao_pelo_simples"),
        data_opcao_simples=data_ou_nada(dados.get("data_opcao_pelo_simples")),
        data_exclusao_simples=data_ou_nada(dados.get("data_exclusao_do_simples")),
        mei=dados.get("opcao_pelo_mei"),
        data_opcao_mei=data_ou_nada(dados.get("data_opcao_pelo_mei")),
        data_exclusao_mei=data_ou_nada(dados.get("data_exclusao_do_mei")),
        fonte=fonte,
    )
    socios = [
        Socio(
            nome=texto_ou_nada(socio.get("nome_socio")),
            tipo=TIPO_DO_SOCIO_NA_MINHA_RECEITA.get(socio.get("identificador_de_socio")),
            qualificacao=texto_ou_nada(socio.get("qualificacao_socio")),
            data_entrada=data_ou_nada(socio.get("data_entrada_sociedade")),
            faixa_etaria=_faixa_etaria(socio.get("faixa_etaria")),
            documento=texto_ou_nada(socio.get("cnpj_cpf_do_socio")),
            fonte=fonte,
        )
        for socio in dados.get("qsa") or []
    ]
    atividades = []
    if cadastro.atividade_principal:
        atividades.append(Atividade(cadastro.atividade_principal, cadastro.atividade_principal_descricao,
                                    True, fonte))
    for secundaria in dados.get("cnaes_secundarios") or []:
        codigo = codigo_da_atividade(secundaria.get("codigo"))
        if codigo:
            atividades.append(Atividade(codigo, texto_ou_nada(secundaria.get("descricao")), False, fonte))
    regime = [
        RegimeTributario(int(linha["ano"]), texto_ou_nada(linha.get("forma_de_tributacao")), fonte)
        for linha in dados.get("regime_tributario") or []
    ]
    return ResultadoDoCadastro(cadastro, socios, atividades, regime)


def _do_opencnpj(dados: dict) -> ResultadoDoCadastro:
    fonte = "OpenCNPJ"
    telefones = [telefone for telefone in dados.get("telefones") or [] if not telefone.get("is_fax")]
    telefone = None
    if telefones:
        telefone = so_digitos(f"{telefones[0].get('ddd') or ''}{telefones[0].get('numero') or ''}")
    atividades = [
        Atividade(codigo_da_atividade(cnae.get("codigo")), texto_ou_nada(cnae.get("descricao")),
                  bool(cnae.get("is_principal")), fonte)
        for cnae in dados.get("cnaes") or []
        if codigo_da_atividade(cnae.get("codigo"))
    ]
    atividades.sort(key=lambda atividade: not atividade.principal)
    principal = atividades[0] if atividades and atividades[0].principal else None
    motivo = dados.get("motivo_situacao_cadastral") or {}
    cadastro = Cadastro(
        cnpj=dados["cnpj"],
        razao_social=texto_ou_nada(dados.get("razao_social")),
        nome_fantasia=texto_ou_nada(dados.get("nome_fantasia")),
        matriz_ou_filial=_primeira_maiuscula(dados.get("matriz_filial")),
        situacao=_primeira_maiuscula(dados.get("situacao_cadastral")),
        data_situacao=data_ou_nada(dados.get("data_situacao_cadastral")),
        motivo_situacao=texto_ou_nada(motivo.get("descricao")),
        situacao_especial=texto_ou_nada(dados.get("situacao_especial")),
        data_situacao_especial=data_ou_nada(dados.get("data_situacao_especial")),
        data_abertura=data_ou_nada(dados.get("data_inicio_atividade")),
        natureza_juridica=texto_ou_nada(dados.get("natureza_juridica")),
        porte=porte_padronizado(dados.get("porte_empresa")),
        capital_social=numero_brasileiro(dados.get("capital_social")),
        atividade_principal=principal.codigo if principal else None,
        atividade_principal_descricao=principal.descricao if principal else None,
        tipo_logradouro=texto_ou_nada(dados.get("tipo_logradouro")),
        logradouro=texto_ou_nada(dados.get("logradouro")),
        numero=texto_ou_nada(dados.get("numero")),
        complemento=texto_ou_nada(dados.get("complemento")),
        bairro=texto_ou_nada(dados.get("bairro")),
        municipio=texto_ou_nada(dados.get("municipio")),
        # O OpenCNPJ só traz o código de município da Receita (outro número, não o do IBGE).
        codigo_ibge=None,
        uf=texto_ou_nada(dados.get("uf")),
        cep=so_digitos(dados.get("cep")),
        telefone=telefone,
        email=_email(dados.get("email")),
        simples=_sim_ou_nao(dados.get("opcao_simples")),
        data_opcao_simples=data_ou_nada(dados.get("data_opcao_simples")),
        data_exclusao_simples=data_ou_nada(dados.get("data_exclusao_simples")),
        mei=_sim_ou_nao(dados.get("opcao_mei")),
        data_opcao_mei=data_ou_nada(dados.get("data_opcao_mei")),
        data_exclusao_mei=data_ou_nada(dados.get("data_exclusao_mei")),
        fonte=fonte,
    )
    socios = [
        Socio(
            nome=texto_ou_nada(socio.get("nome_socio")),
            tipo=texto_ou_nada(socio.get("identificador_socio")),
            qualificacao=texto_ou_nada(socio.get("qualificacao_socio")),
            data_entrada=data_ou_nada(socio.get("data_entrada_sociedade")),
            faixa_etaria=_faixa_etaria(socio.get("faixa_etaria")),
            documento=texto_ou_nada(socio.get("cnpj_cpf_socio")),
            fonte=fonte,
        )
        for socio in dados.get("QSA") or []
    ]
    return ResultadoDoCadastro(cadastro, socios, atividades, [])


def porte_padronizado(texto) -> str | None:
    """Cada fonte escreve o porte de um jeito ("MICRO EMPRESA", "Microempresa (ME)"...)."""
    texto = (texto_ou_nada(texto) or "").lower()
    if not texto:
        return None
    if "micro" in texto:
        return "Microempresa"
    if "pequeno" in texto:
        return "Empresa de Pequeno Porte"
    if "demais" in texto:
        return "Demais"
    return "Não informado"


def _primeira_maiuscula(texto) -> str | None:
    texto = texto_ou_nada(texto)
    return texto.capitalize() if texto else None


def _faixa_etaria(texto) -> str | None:
    texto = texto_ou_nada(texto)
    if texto and texto.startswith("Entre "):
        texto = texto[len("Entre "):]
    return texto


def _email(texto) -> str | None:
    texto = texto_ou_nada(texto)
    return texto.lower() if texto else None


def _sim_ou_nao(texto) -> bool | None:
    texto = (texto_ou_nada(texto) or "").upper()
    if texto in ("S", "SIM"):
        return True
    if texto in ("N", "NAO", "NÃO"):
        return False
    return None
