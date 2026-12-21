# Plano e fontes

Estado em 21/12/2026, versão 0.2.0.

## O que o pacote faz

- `cnpj_valido()` e `cnpj_formatar()`: inclusive o CNPJ alfanumérico (IN RFB 2.229/2024, desde julho de
  2026). Cada caractere vale o código ASCII menos 48; pesos e regra do módulo 11 de sempre.
- `cnpj_gerar()` (pedido do usuário em 21/12/2026, a partir da ideia do pybrdocs): CNPJs falsos de matriz,
  com os dígitos certos, para teste. Sem semente própria: no R, `set.seed()`; no Python, `random.seed()`.
- `empresa()`: cadastro (com código IBGE e situação especial), sócios, atividades, regime tributário,
  inscrições estaduais, fornecedor do governo federal, licitações ganhas e sanções, cada parte com sua fonte
  e seu tratamento de erro.

## Fontes aceitas

| Fonte | Endereço | Para quê | Limite |
|---|---|---|---|
| Minha Receita | `https://minhareceita.org/{cnpj}` | cadastro, sócios, CNAEs, regime tributário | sem limite anunciado; atrás do Cloudflare, cache de 5 dias |
| OpenCNPJ | `https://api.opencnpj.org/{cnpj}` | reserva do cadastro (não traz regime tributário) | 300 por minuto |
| CNPJ.ws público | `https://publica.cnpj.ws/cnpj/{cnpj}` | inscrições estaduais | 3 por minuto |
| Compras.gov.br, fornecedor | `/modulo-fornecedor/1_consultarFornecedor?pagina=1&cnpj=&ativo=true` | habilitação, porte, linhas de fornecimento | `ativo` é obrigatório |
| Compras.gov.br, licitações 14.133 | `/modulo-contratacoes/3_consultarResultadoItensContratacoes_PNCP_14133` | itens ganhos | datas obrigatórias; até 500 por página; o pacote para em 10 páginas e avisa |
| TCU, Consulta Consolidada de Pessoa Jurídica | `https://certidoes-apf.apps.tcu.gov.br/api/rest/publico/certidoes/{cnpj}?seEmitirPDF=false` | inidôneos do TCU, CEIS, CNEP, CNIA | sem limite anunciado; documentada na página de webservices do TCU; pode ficar fora das 20h às 21h |
| Ministério do Trabalho, Cadastro de Empregadores | `https://www.gov.br/trabalho-e-emprego/pt-br/assuntos/inspecao-do-trabalho/areas-de-atuacao/cadastro_de_empregadores.csv` | lista suja do trabalho escravo | arquivo de ~76 KB, uma vez por sessão; robots.txt do gov.br permite |

Minha Receita, OpenCNPJ e CNPJ.ws leem o mesmo arquivo mensal de dados abertos do CNPJ da Receita Federal.
O código IBGE vem de `codigo_municipio_ibge` do Minha Receita; o OpenCNPJ só tem o código de município da
Receita (outra tabela), então ali o código IBGE fica vazio, com aviso.

### Sanções

- TCU: a resposta traz `certidoes`, uma por lista (`tipo` Inidôneos, CEIS, CNEP, CNIA), com `situacao`
  `NADA_CONSTA`, `CONSTA` ou `SISTEMA_INDISPONIVEL` (visto em 21/12/2026 no CNIA). Indisponível vira
  situação vazia e aviso. Quando consta, o detalhe é a `observacao` (ou o link da consulta manual).
- Lista suja: CSV com `;`, latin-1, CRLF, 10 colunas (ID, ano da ação fiscal, UF, empregador, CNPJ/CPF,
  estabelecimento, trabalhadores, CNAE, decisão, inclusão). A coluna de inclusão pode trazer períodos
  ("06/10/2025 a 05/02/2026, 19/08/2026"), então vai como texto no detalhe. Busca pela raiz do CNPJ.
- Fora: Cadastro de Empregadores em Ajustamento de Conduta (CEAC), que muda de nome de arquivo a cada
  edição; lista de devedores contumazes da Receita (poucas empresas, dívidas acima de R$ 15 milhões).

### PGFN (dívida ativa da União), por arquivo

`https://dadosabertos.pgfn.gov.br/AAAA_trimestre_TT/` (trimestres desde 2020), três zips: `Sistema_SIDA`
(1,44 GB; 6 CSVs que somam 9,8 GB), `Previdenciario` (79 MB) e `FGTS` (18,5 MB). CSV com `;`, latin-1, CNPJ
formatado na 1a coluna, CPF mascarado (`XXX123.456XX`), data `dd/mm/aaaa` (01/01/1000 = sem data), valor com
ponto. O previdenciário tem `TIPO_CREDITO` no lugar de `RECEITA_PRINCIPAL`; o FGTS tem `ENTIDADE_RESPONSAVEL`
e `UNIDADE_INSCRICAO` a mais. Sem robots.txt. Medido em 21/12/2026: o R lê uns 23 MB/s descompactados.

Não há API pública por CNPJ: o site Dívida Aberta (`www.dividaaberta.pgfn.gov.br`, para onde
`www.listadevedores.pgfn.gov.br` redireciona) só tem a API interna da página, que a regra proíbe usar.

## Fontes recusadas

| Fonte | Por quê |
|---|---|
| BrasilAPI | `robots.txt` com `Disallow: /api/*` |
| BrazilDataAPI | o usuário relata que cai com frequência |
| Certidões (CND federal, CRF do FGTS), consulta do Simples, Sintegra | captcha |
| CADIN | exige login |
| API do Portal da Transparência (CEIS, CNEP) | exige chave (CEIS e CNEP vêm pela consulta do TCU) |
| Arquivos grandes de dados abertos (CGU, Ibama) | o usuário escolheu só consulta direta (a PGFN virou exceção) |
| Certidões do SICAF (`/modulo-fornecedor/2_consultarComprovanteNivelCadastramento`) | funciona, mas só para quem está no SICAF; nenhuma das empresas que o usuário acompanha está, e ele preferiu deixar de fora |
| CND, FGTS e CNDT pelo Serpro | site com captcha; API paga com contrato |
| Licitações da Lei 8.666 no Compras.gov.br | a consulta não filtra pelo fornecedor |

## Ideias para depois

- Nome do órgão e descrição do item nas licitações (a consulta de itens não traz; precisaria de mais uma
  consulta por contratação).
