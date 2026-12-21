"""Gera os zips de teste da PGFN em casos/pgfn/, no formato dos dados abertos.

Mesmo cabeçalho, separador (;), codificação (latin-1) e fim de linha dos
arquivos de verdade, mas só com devedores inventados (CNPJ começando com ZZ).
Inclui de propósito: devedor pessoa física mascarado, nome com ponto e vírgula,
data 01/01/1000 (a PGFN usa quando não tem a data) e um arquivo só com cabeçalho.

Uso: python ferramentas/gerar_zips_pgfn.py
"""

from __future__ import annotations

import zipfile
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
PASTA = RAIZ / "casos" / "pgfn" / "2026_trimestre_03"

CABECALHO_SIDA = ("CPF_CNPJ;TIPO_PESSOA;TIPO_DEVEDOR;NOME_DEVEDOR;UF_DEVEDOR;UNIDADE_RESPONSAVEL;NUMERO_INSCRICAO;"
                  "TIPO_SITUACAO_INSCRICAO;SITUACAO_INSCRICAO;RECEITA_PRINCIPAL;DATA_INSCRICAO;INDICADOR_AJUIZADO;"
                  "VALOR_CONSOLIDADO")
CABECALHO_PREVIDENCIARIO = ("CPF_CNPJ;TIPO_PESSOA;TIPO_DEVEDOR;NOME_DEVEDOR;UF_DEVEDOR;UNIDADE_RESPONSAVEL;"
                            "NUMERO_INSCRICAO;TIPO_SITUACAO_INSCRICAO;SITUACAO_INSCRICAO;TIPO_CREDITO;"
                            "DATA_INSCRICAO;INDICADOR_AJUIZADO;VALOR_CONSOLIDADO")
CABECALHO_FGTS = ("CPF_CNPJ;TIPO_PESSOA;TIPO_DEVEDOR;NOME_DEVEDOR;UF_DEVEDOR;UNIDADE_RESPONSAVEL;"
                  "ENTIDADE_RESPONSAVEL;UNIDADE_INSCRICAO;NUMERO_INSCRICAO;TIPO_SITUACAO_INSCRICAO;"
                  "SITUACAO_INSCRICAO;RECEITA_PRINCIPAL;DATA_INSCRICAO;INDICADOR_AJUIZADO;VALOR_CONSOLIDADO")

ARQUIVOS = {
    "Dados_abertos_Sistema_SIDA.zip": {
        "arquivo_lai_SIDA_1_202609.csv": [
            CABECALHO_SIDA,
            ("ZZ.ZZZ.ZZY/0001-47;Pessoa jurídica;PRINCIPAL;OUTRA EMPRESA ZZ LTDA;MG;MINAS GERAIS;8000000000009;"
            "Em cobrança;ATIVA EM COBRANCA;Receita da dívida ativa - IRPJ;02/02/2022;NAO;77.00"),
            ("ZZ.ZZZ.ZZZ/0001-91;Pessoa jurídica;PRINCIPAL;ZZ COMÉRCIO DE PEÇAS DE TESTE LTDA;SP;SAO PAULO;"
            "8000000000001;Em cobrança;ATIVA AJUIZADA;Receita da dívida ativa - COFINS;15/03/2021;SIM;12345.67"),
            ("XXX000.000XX;Pessoa física;CORRESPONSAVEL;FULANA ZZ DE TESTE;SP;SAO PAULO;8000000000001;"
            "Em cobrança;ATIVA AJUIZADA;Receita da dívida ativa - COFINS;15/03/2021;SIM;12345.67"),
        ],
        "arquivo_lai_SIDA_2_202609.csv": [
            CABECALHO_SIDA,
            ("ZZ.ZZZ.ZZZ/0002-72;Pessoa jurídica;PRINCIPAL;ZZ COMÉRCIO; FILIAL DE TESTE LTDA;RJ;RIO DE JANEIRO;"
            "8000000000002;Benefício fiscal;ATIVA EM COBRANCA;Receita da dívida ativa - PIS;01/01/1000;NAO;500.00"),
        ],
        "arquivo_lai_SIDA_-1_202609.csv": [CABECALHO_SIDA],
    },
    "Dados_abertos_Previdenciario.zip": {
        "arquivo_lai_PREV_1_202609.csv": [
            CABECALHO_PREVIDENCIARIO,
            ("ZZ.ZZZ.ZZZ/0001-91;Pessoa jurídica;Principal;ZZ COMÉRCIO DE PEÇAS DE TESTE LTDA;SP;SAO PAULO;"
            "300000001;Garantia;GARANTIA - DEPOSITO;CONTRIBUICOES PREVIDENCIARIAS;10/10/2019;NAO;999.99"),
        ],
    },
    "Dados_abertos_FGTS.zip": {
        "arquivo_lai_FGTS_1_202609.csv": [
            CABECALHO_FGTS,
            ("ZZ.ZZZ.ZZY/0001-47;Pessoa jurídica;Principal;OUTRA EMPRESA ZZ LTDA;MG;MINAS GERAIS;PGFN;"
            "MINAS GERAIS;FGMG202600001;Em cobrança;ENC PROTESTO;Contribuições FGTS;05/05/2026;NAO;321.00"),
        ],
    },
}


if __name__ == "__main__":
    PASTA.mkdir(parents=True, exist_ok=True)
    for nome_do_zip, membros in ARQUIVOS.items():
        with zipfile.ZipFile(PASTA / nome_do_zip, "w", compression=zipfile.ZIP_DEFLATED) as arquivo_zip:
            for nome_do_membro, linhas in membros.items():
                conteudo = "\r\n".join(linhas) + "\r\n"
                # Data fixa, para o zip sair igual toda vez.
                info = zipfile.ZipInfo(nome_do_membro, date_time=(2026, 10, 21, 0, 0, 0))
                info.compress_type = zipfile.ZIP_DEFLATED
                arquivo_zip.writestr(info, conteudo.encode("latin-1"))
        print(f"{nome_do_zip}: {len(membros)} arquivos")
