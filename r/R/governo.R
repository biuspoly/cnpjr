# Compras do governo federal (Compras.gov.br, dados abertos).
#
# Duas consultas: o cadastro de fornecedor (SICAF) e os itens que a empresa
# ganhou em licitações da Lei 14.133 publicadas no PNCP. Licitações da lei
# antiga (8.666) não entram: essa consulta não aceita filtrar pelo fornecedor.

ENDERECO_COMPRAS = "https://dadosabertos.compras.gov.br"
LICITACOES_POR_PAGINA = 500
PAGINAS_MAXIMAS_DE_LICITACOES = 10
FONTE_DO_GOVERNO = "Compras.gov.br"

endereco_do_fornecedor = function(cnpj) {
  paste0(ENDERECO_COMPRAS, "/modulo-fornecedor/1_consultarFornecedor?pagina=1&cnpj=", cnpj, "&ativo=true")
}

endereco_das_licitacoes = function(cnpj, pagina, desde, ate) {
  paste0(ENDERECO_COMPRAS, "/modulo-contratacoes/3_consultarResultadoItensContratacoes_PNCP_14133",
         "?pagina=", pagina, "&tamanhoPagina=", LICITACOES_POR_PAGINA, "&niFornecedor=", cnpj,
         "&dataResultadoPncpInicial=", format(desde, "%Y-%m-%d"),
         "&dataResultadoPncpFinal=", format(ate, "%Y-%m-%d"))
}

licitacoes_vazias = function() {
  data.frame(data_resultado = as.Date(character()), orgao_cnpj = character(), uf_orgao = character(),
             contratacao_pncp = character(), item = integer(), quantidade = numeric(),
             valor_unitario = numeric(), valor_total = numeric(), situacao = character(),
             fonte = character(), stringsAsFactors = FALSE)
}

consultar_fornecedor = function(cnpj) {
  resposta = baixar(endereco_do_fornecedor(cnpj))
  resultado = NULL
  if (resposta$status == 200L) {
    resultado = json_da_resposta(resposta)$resultado
  }
  if (length(resultado) == 0) {
    return(list(
      resultado = NULL,
      avisos = "N\u00e3o est\u00e1 no cadastro de fornecedores ativos do governo federal (Compras.gov.br)"
    ))
  }
  fornecedor = resultado[[1]]
  linhas = character()
  for (linha in fornecedor$linhasFornecimento) {
    descricao = texto_ou_na(linha$descricao)
    if (!is.na(descricao)) {
      linhas = c(linhas, descricao)
    }
  }
  linhas_fornecimento = NA_character_
  if (length(linhas) > 0) {
    linhas_fornecimento = paste(linhas, collapse = "; ")
  }
  habilitacao = texto_ou_na(fornecedor$statusHabilitacaoGeral)
  habilitado = NA
  if (!is.na(habilitacao)) {
    habilitado = tolower(habilitacao) == "sim"
  }
  governo = data.frame(habilitado = habilitado, porte = texto_ou_na(fornecedor$porteEmpresaNome),
                       linhas_fornecimento = linhas_fornecimento, fonte = FONTE_DO_GOVERNO,
                       stringsAsFactors = FALSE)
  list(resultado = governo, avisos = character())
}

consultar_licitacoes = function(cnpj, desde, ate) {
  linhas = list()
  avisos = character()
  for (pagina in seq_len(PAGINAS_MAXIMAS_DE_LICITACOES)) {
    resposta = baixar(endereco_das_licitacoes(cnpj, pagina, desde, ate))
    if (resposta$status == 404L) {
      break
    }
    dados = json_da_resposta(resposta)
    for (item in dados$resultado) {
      linhas[[length(linhas) + 1]] = linha_da_licitacao(item)
    }
    paginas_restantes = 0
    if (!is.null(dados$paginasRestantes)) {
      paginas_restantes = dados$paginasRestantes
    }
    if (paginas_restantes == 0) {
      break
    }
    if (pagina == PAGINAS_MAXIMAS_DE_LICITACOES) {
      avisos = c(avisos, paste0("Licita\u00e7\u00f5es cortadas em ", length(linhas), " itens (h\u00e1 mais ",
                                paginas_restantes, " p\u00e1ginas): diminua o per\u00edodo"))
    }
  }
  list(resultado = juntar_linhas(linhas, licitacoes_vazias()), avisos = avisos)
}

linha_da_licitacao = function(item) {
  orgao_cnpj = cnpj_limpo(texto_ou_na(item$orgaoEntidadeCnpj))
  if (orgao_cnpj == "") {
    orgao_cnpj = NA_character_
  }
  list(
    data_resultado = data_ou_na(item$dataResultadoPncp),
    orgao_cnpj = orgao_cnpj,
    uf_orgao = texto_ou_na(item$unidadeOrgaoUfSigla),
    contratacao_pncp = texto_ou_na(item$idContratacaoPNCP),
    item = inteiro_ou_na(item$numeroItemPncp),
    quantidade = numero_ou_na(item$quantidadeHomologada),
    valor_unitario = numero_ou_na(item$valorUnitarioHomologado),
    valor_total = numero_ou_na(item$valorTotalHomologado),
    situacao = texto_ou_na(item$situacaoCompraItemResultadoNome),
    fonte = FONTE_DO_GOVERNO
  )
}
