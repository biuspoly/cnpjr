# empresasbr

Pacotes de dados de empresa brasileira, **um em R e um em Python, com o mesmo comportamento**: tudo o que se
acha de graça pelo CNPJ (cadastro da Receita, sócios, atividades, regime tributário, inscrições estaduais,
fornecedor e licitações do governo federal, sanções). Projeto pessoal do Marlon (biuspoly), parte do portfólio dele,
irmão do veiculosbr (tudo pela placa) e do RJud (tudo pelo número do processo).

Decisões e fontes: `docs/plano.md` (fontes aceitas e recusadas, e por quê). O README é o que o usuário do
pacote lê.

## Estrutura

`casos/` (casos de teste em JSON + `respostas/` gravadas, ligadas ao endereço por `respostas/indice.json`) é
a fonte; `r/tests/testthat/casos` é cópia. Mudou `casos/`, o `README.md` ou a `LICENSE`:
`python ferramentas/sincronizar.py`.

Testar:
- Python: `cd python && uv run pytest && uv run ruff check src tests ../ferramentas`
- R: `R CMD build r` e `R CMD check --as-cran --no-manual empresasbr_*.tar.gz` (sem LaTeX nesta máquina);
  antes, `roxygen2::roxygenise()` dentro de `r/` se mudou documentação ou export.

## Regras

- **Responder em português (PT-BR).** Código, nomes de função e documentação também em português.
- **Escrever como o usuário escreve** (pedido dele): nomes descritivos, nada de `x`, `df`, `tmp`, `i`; no R,
  `=` para atribuir, R base, passo a passo com `if`/`else`; no Python, funções curtas, constantes com nome.
  Comentário só para o "porquê".
- **Nada da empresa entra aqui.** O usuário trabalha num grupo de revendas, e o código e os dados de lá
  (CNPJs, chaves de NF-e, regras internas) não podem ser copiados nem consultados. Tudo é escrito do zero.
  Nos testes, só CNPJs inventados começando com ZZ (`ZZZZZZZZ000191` etc., gerados por `completar_digitos`)
  e nomes inventados; nenhuma pessoa real. Conferência ao vivo só com o CNPJ do Banco do Brasil
  (00.000.000/0001-91), que é o exemplo de toda documentação.
- **R e Python dão a mesma resposta.** Mesmos nomes de função, mesmos casos em `casos/*.json`.
- **Toda documentação diz de onde vem o dado**: a seção "De onde vêm os dados" do README e do `?empresasbr`,
  e a coluna `fonte` em todo resultado. Fonte nova = linha nova nas duas e em `docs/plano.md`.
- **Nunca contornar Cloudflare, captcha, login ou bloqueio**, nem com navegador sem tela, nem procurando API
  escondida no JavaScript do site. Respeitar o `robots.txt` (por isso a BrasilAPI ficou de fora).
- **Só consulta direta, nada é gravado em disco** (decisão do usuário). Só a memória da sessão, para não
  repetir a mesma consulta. **Exceção decidida em 21/12/2026:** `get_dividas_pgfn()` baixa os arquivos
  trimestrais da PGFN, como o PNADcIBGE: na pasta temporária do R (apagada ao fechar) ou em `pasta =`, se o
  usuário pedir. Lê direto do zip (o SIDA descompactado passa de 10 GB). Os zips de teste ficam em
  `casos/pgfn/` e saem de `ferramentas/gerar_zips_pgfn.py`. Por enquanto só no R (o usuário não quis no
  Python).
- **Uma fonte que falha não derruba as outras.** Cada parte (`cadastro`, `inscricoes`, `governo`, `sancoes`) tem
  seu próprio `try` (em `sancoes`, cada uma das duas fontes também); o motivo vai para `erros`, e o que faltou ou veio de fonte reserva vai para `avisos`.
- **Lista pública enxuta**: `cnpj_valido`, `cnpj_formatar`, `cnpj_gerar`, `empresa` e (só no R)
  `get_dividas_pgfn`, nome escolhido pelo usuário. Função nova pública só se o usuário pedir.
- **Não gastar cota nem paciência dos sites.** CNPJ.ws público: 3 por minuto (o pacote espera 20 s).
  OpenCNPJ: 300 por minuto. Desenvolver com as respostas gravadas e consultar ao vivo no máximo uma vez.
- **CRAN:** strings do código R só em ASCII, com `\u00e3` no lugar do acento (comentário e roxygen podem
  ter acento). A ferramenta de escrita de arquivo transforma `\u00e3` na própria letra; depois de escrever um
  `.R`, conferir com `R CMD check` (ou `tools::showNonASCIIfile`). Caminho de arquivo dentro do pacote R com
  até 100 caracteres: por isso as respostas gravadas têm nome curto e o `indice.json` liga ao endereço.
- **`Rscript -e` com várias linhas pode derrubar o R**: rodar R por arquivo `.R`.
- **Sem emoji em arquivo-fonte**, nem em comentário.
