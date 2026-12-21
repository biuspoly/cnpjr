"""Consulta pela linha de comando: python -m empresasbr CNPJ [CNPJ ...]

Mostra o cadastro, os sócios, as atividades, as inscrições estaduais, as
vendas ao governo federal e as sanções de cada CNPJ, com a fonte de cada parte.
"""

from __future__ import annotations

import argparse
import sys

from .cnpj import cnpj_formatar, cnpj_valido
from .empresa import empresa

SOCIOS_MOSTRADOS = 10


def mostrar_empresa(cnpj: str) -> None:
    print(f"=== {cnpj_formatar(cnpj) or cnpj}")
    if not cnpj_valido(cnpj):
        print("CNPJ inválido")
        return
    resultado = empresa(cnpj)
    cadastro = resultado.cadastro
    if cadastro is not None:
        print(f"razão social:        {cadastro.razao_social or '-'}")
        print(f"nome fantasia:       {cadastro.nome_fantasia or '-'}")
        print(f"situação:            {cadastro.situacao or '-'} desde {cadastro.data_situacao or '-'}")
        if cadastro.situacao_especial:
            print(f"situação especial:   {cadastro.situacao_especial} desde "
                  f"{cadastro.data_situacao_especial or '-'}")
        print(f"aberta em:           {cadastro.data_abertura or '-'}  ({cadastro.matriz_ou_filial or '-'})")
        print(f"natureza jurídica:   {cadastro.natureza_juridica or '-'}")
        print(f"porte:               {cadastro.porte or '-'}  capital {em_reais(cadastro.capital_social)}")
        print(f"Simples / MEI:       {sim_ou_nao(cadastro.simples)} / {sim_ou_nao(cadastro.mei)}")
        print(f"endereço:            {endereco(cadastro)}")
        print(f"telefone / e-mail:   {cadastro.telefone or '-'} / {cadastro.email or '-'}")
        print(f"fonte do cadastro:   {cadastro.fonte}")
    for atividade in resultado.atividades:
        marca = "principal " if atividade.principal else "secundária"
        print(f"atividade {marca}: {atividade.codigo}  {atividade.descricao or '-'}")
    for socio in resultado.socios[:SOCIOS_MOSTRADOS]:
        print(f"sócio: {socio.nome}  ({socio.qualificacao or '-'}, desde {socio.data_entrada or '-'})")
    if len(resultado.socios) > SOCIOS_MOSTRADOS:
        print(f"... e mais {len(resultado.socios) - SOCIOS_MOSTRADOS} sócios")
    for inscricao in resultado.inscricoes_estaduais:
        situacao = "ativa" if inscricao.ativa else "inativa"
        print(f"inscrição estadual {inscricao.uf}: {inscricao.inscricao} ({situacao})")
    if resultado.governo is not None:
        print(f"fornecedor do governo: habilitado {sim_ou_nao(resultado.governo.habilitado)}; "
              f"{resultado.governo.linhas_fornecimento or 'sem linhas de fornecimento'}")
    if resultado.licitacoes:
        total = sum(licitacao.valor_total or 0 for licitacao in resultado.licitacoes)
        print(f"licitações ganhas (14.133): {len(resultado.licitacoes)} itens, {em_reais(total)}")
    for sancao in resultado.sancoes:
        detalhe = f"  ({sancao.detalhe})" if sancao.detalhe else ""
        print(f"sanção, {sancao.lista}: {sancao.situacao or 'sem resposta'}{detalhe}")
    for aviso in resultado.avisos:
        print(f"aviso: {aviso}")
    for parte, erro in resultado.erros.items():
        print(f"erro em {parte}: {erro}")
    print()


def endereco(cadastro) -> str:
    pedacos = [cadastro.tipo_logradouro, cadastro.logradouro, cadastro.numero, cadastro.complemento,
               cadastro.bairro, cadastro.municipio, cadastro.uf, cadastro.cep]
    return ", ".join(pedaco for pedaco in pedacos if pedaco) or "-"


def sim_ou_nao(valor) -> str:
    if valor is None:
        return "-"
    return "sim" if valor else "não"


def em_reais(valor) -> str:
    if valor is None:
        return "-"
    return f"R$ {valor:,.2f}".replace(",", "X").replace(".", ",").replace("X", ".")


def principal() -> None:
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    leitor = argparse.ArgumentParser(prog="empresasbr", description=__doc__.splitlines()[0])
    leitor.add_argument("cnpjs", nargs="*", help="um ou mais CNPJs")
    argumentos = leitor.parse_args()
    cnpjs = argumentos.cnpjs or input("CNPJ: ").split()
    for cnpj in cnpjs:
        mostrar_empresa(cnpj)


if __name__ == "__main__":
    principal()
