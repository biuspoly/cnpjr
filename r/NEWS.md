# empresasbr 0.2.0

* `cnpj_gerar()`: CNPJs falsos, com os dígitos verificadores certos, para
  teste (só números ou, com `alfanumerico = TRUE`, com letras na raiz).
* A ajuda de `get_dividas_pgfn()` deixa claro que uma dívida paga pode levar
  até três meses para sumir do arquivo da PGFN.

# empresasbr 0.1.0

Primeira versão (R e Python, com os mesmos casos de teste).

* `cnpj_valido()` e `cnpj_formatar()`, inclusive o CNPJ com letras (alfanumérico).
* `empresa()`: tudo o que se acha de graça pelo CNPJ, cada parte com sua fonte:
  - `cadastro`: Receita Federal pelo Minha Receita (ou pelo OpenCNPJ, se ele
    falhar): cadastro com código IBGE do município e situação especial, sócios,
    atividades e regime tributário;
  - `inscricoes`: inscrições estaduais, pelo CNPJ.ws público;
  - `governo`: fornecedor do governo federal e licitações ganhas (Lei 14.133),
    pelos dados abertos do Compras.gov.br;
  - `sancoes`: licitantes inidôneos do TCU, CEIS e CNEP da CGU e improbidade do
    CNJ (consulta pública do TCU), e a lista suja do trabalho escravo do
    Ministério do Trabalho.
* `get_dividas_pgfn()` (só no R): dívida ativa da União pelos arquivos
  trimestrais de dados abertos da PGFN, com corresponsáveis opcionais.
