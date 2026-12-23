# cnpjr

Tudo o que se acha de graça pelo CNPJ, em R e em Python, com a mesma resposta nos dois.

- Confere e formata o CNPJ, inclusive o **CNPJ com letras** (alfanumérico), que a Receita dá desde julho de 2026.
- Numa consulta só: cadastro da Receita Federal, sócios, atividades (CNAE), regime tributário, inscrições estaduais, cadastro de fornecedor do governo federal, itens ganhos em licitações e sanções (TCU, CGU, CNJ e lista suja do trabalho escravo).
- Se uma fonte cai, só aquela parte vem vazia, com o motivo. O resto vem normalmente.
- Dívida ativa da União (PGFN), pelos arquivos de dados abertos (só no R, por enquanto).
- Sem captcha, sem login, sem chave. Nada é gravado em disco, fora os arquivos da PGFN, se você usar a função de dívidas.

Até a versão 0.1.0, o pacote se chamava `empresasbr`. O nome mudou porque já existe outro `empresasbr` no R-universe, de outro autor, que é um pacote diferente: ele trabalha com a base inteira da Receita.

## Instalação

```r
# R, pelo R-universe (o pacote já compilado)
install.packages("cnpjr", repos = c("https://biuspoly.r-universe.dev", "https://cloud.r-project.org"))

# ou direto do GitHub
remotes::install_github("biuspoly/cnpjr", subdir = "r")
```

```bash
# Python
pip install "git+https://github.com/biuspoly/cnpjr#subdirectory=python"
```

## Uso

```r
library(cnpjr)

cnpj_valido(c("00.000.000/0001-91", "12.ABC.345/01DE-35", "00000000000192"))
#> [1]  TRUE  TRUE FALSE
cnpj_formatar("12abc34501de35")
#> [1] "12.ABC.345/01DE-35"
cnpj_gerar(3)                          # CNPJs falsos, com os dígitos certos, para teste
cnpj_gerar(alfanumerico = TRUE)        # com letras na raiz

banco = empresa("00.000.000/0001-91")
banco                      # resumo
banco$cadastro             # uma linha: razão social, situação (e situação especial), porte, capital,
                           # endereço com código IBGE do município, Simples, MEI...
banco$socios               # nome, tipo, qualificação, data de entrada, faixa etária
banco$atividades           # CNAE principal e secundárias
banco$regime_tributario    # ano e forma de tributação (lucro real, presumido...)
banco$inscricoes_estaduais # UF, inscrição, ativa
banco$governo              # fornecedor do governo federal: habilitado, linhas de fornecimento
banco$licitacoes           # itens ganhos em licitações (Lei 14.133), do último ano
banco$sancoes              # uma linha por lista: "Nada consta" ou "Consta", com o detalhe
banco$avisos; banco$erros  # o que faltou e por quê

# só uma parte, ou outro período de licitações
empresa("00000000000191", partes = "cadastro")
empresa("00000000000191", partes = "governo", licitacoes_desde = "2025-01-01", licitacoes_ate = "2025-12-31")
```

```python
from cnpjr import cnpj_valido, cnpj_formatar, cnpj_gerar, empresa

cnpj_gerar()      # um CNPJ falso, para teste
cnpj_gerar(3)     # uma lista com três

banco = empresa("00.000.000/0001-91")
banco.cadastro.razao_social
banco.socios[0].nome
banco.licitacoes
banco.sancoes
```

### Sanções

`empresa()` traz uma linha para cada lista, com `situacao` "Nada consta" ou "Consta" (e o detalhe quando consta). Quando o sistema de uma lista está fora do ar, a situação vem vazia, com um aviso.

| Lista | Dono | O que é |
|---|---|---|
| Licitantes inidôneos | TCU | proibidas de participar de licitação federal |
| CEIS | CGU | empresas inidôneas e suspensas, em qualquer esfera de governo |
| CNEP | CGU | empresas punidas pela Lei Anticorrupção |
| CNIA | CNJ | condenações por improbidade administrativa |
| Trabalho escravo (lista suja) | Ministério do Trabalho | empregadores flagrados com trabalho análogo ao de escravo |

As quatro primeiras vêm da consulta pública do TCU, que confere cada lista na hora. A lista suja é um arquivo que o Ministério do Trabalho atualiza duas vezes por ano; a busca é pela raiz do CNPJ, porque a lista traz o estabelecimento fiscalizado, que pode ser uma filial.

Pela linha de comando: `python -m cnpjr 00000000000191`.

### Dívida ativa da União (PGFN), só no R por enquanto

A PGFN (Procuradoria-Geral da Fazenda Nacional) não tem consulta por CNPJ que um programa possa usar: publica, a cada trimestre, três arquivos com todas as dívidas. `get_dividas_pgfn()` baixa os arquivos, como o pacote PNADcIBGE faz com a PNAD, e procura os CNPJs lá dentro. A procura é feita no seu computador: os CNPJs não são enviados a lugar nenhum.

```r
get_dividas_pgfn("00.000.000/0001-91")                                # trimestre mais recente
get_dividas_pgfn(cnpjs, ano = 2025, trimestre = 4)                    # outro trimestre
get_dividas_pgfn(cnpjs, tipos = c("previdenciario", "fgts"))          # sem baixar o SIDA (1,4 GB)
get_dividas_pgfn(cnpjs, pasta = "C:/pgfn")                            # guarda os arquivos para as próximas vezes
get_dividas_pgfn(cnpjs, corresponsaveis = TRUE)                       # e quem mais responde pelas mesmas dívidas
```

Com `corresponsaveis = TRUE`, vêm também as pessoas e empresas que a PGFN responsabilizou pelas mesmas inscrições (sócios, administradores, grupo econômico), com CPF mascarado como a PGFN publica. Lê os arquivos duas vezes: leva quase o dobro do tempo.

| Arquivo | Dívida | Tamanho | Tempo para procurar |
|---|---|---|---|
| `sida` | tributos federais (IRPJ, CSLL, PIS, Cofins...) | 1,4 GB | uns 7 minutos |
| `previdenciario` | INSS | 80 MB | uns 25 segundos |
| `fgts` | FGTS | 20 MB | uns 5 segundos |

- Sem `pasta`, os arquivos ficam na pasta temporária do R e são apagados quando o R fecha; na mesma sessão, não baixa de novo.
- A PGFN publica um arquivo novo a cada 3 meses, e cada um é uma foto das dívidas daquele momento. Uma dívida paga ou parcelada continua aparecendo até sair o próximo arquivo (pode levar até 3 meses para sumir), e uma dívida nova só aparece no próximo. Para a situação do dia: site [Dívida Aberta](https://www.dividaaberta.pgfn.gov.br).
- A dívida costuma estar no CNPJ da matriz: por padrão (`pela_raiz = TRUE`) a busca pega matriz e filiais.

## De onde vêm os dados

Tudo é consultado na hora; nada vem dentro do pacote.

| Informação | Fonte | Observação |
|---|---|---|
| Cadastro, sócios, atividades, regime tributário, código IBGE | [Minha Receita](https://minhareceita.org) | lê os dados abertos do CNPJ que a Receita Federal publica todo mês |
| O mesmo, quando o Minha Receita falha | [OpenCNPJ](https://opencnpj.org) | mesmos dados abertos; não traz o regime tributário nem o código IBGE |
| Inscrições estaduais | CNPJ.ws público (publica.cnpj.ws) | 3 consultas por minuto |
| Fornecedor do governo federal e licitações ganhas | [Compras.gov.br, dados abertos](https://dadosabertos.compras.gov.br) | só licitações da Lei 14.133 (as da lei antiga, 8.666, não entram) |
| Sanções: licitantes inidôneos (TCU), CEIS e CNEP (CGU), improbidade (CNJ) | [TCU, Consulta Consolidada de Pessoa Jurídica](https://certidoes-apf.apps.tcu.gov.br) | API pública, sem chave; o TCU confere cada lista na hora |
| Trabalho escravo (lista suja) | [Ministério do Trabalho, Cadastro de Empregadores](https://www.gov.br/trabalho-e-emprego/pt-br/assuntos/inspecao-do-trabalho/areas-de-atuacao/combate-ao-trabalho-escravo-e-analogo-ao-de-escravo) | arquivo pequeno, atualizado duas vezes por ano |
| Dívida ativa da União (`get_dividas_pgfn()`) | [PGFN, dados abertos](https://dadosabertos.pgfn.gov.br) | arquivos trimestrais; a função baixa e procura dentro |

- Os dados abertos da Receita saem uma vez por mês: mudança recente na empresa pode ainda não aparecer.
- O CPF dos sócios vem mascarado na origem (`***123456**`).
- Certidões (CND, FGTS), consulta do Simples e Sintegra pedem captcha: ficam de fora.

## Boa conduta com os sites

O pacote se identifica (`cnpjr/<versão>` e o endereço deste repositório), espera entre duas consultas ao mesmo site (20 s no CNPJ.ws; 1 s no Minha Receita, no Compras.gov.br, no TCU e no gov.br; meio segundo no OpenCNPJ) e, quando um site recusa por limite de consultas, fica 10 minutos sem consultá-lo. A mesma consulta feita de novo na mesma sessão não volta à internet.

## Licença

MIT.
