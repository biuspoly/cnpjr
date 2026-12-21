# Os testes nunca vão à rede: leem casos/respostas.
withr::local_envvar(
  EMPRESASBR_RESPOSTAS_GRAVADAS = normalizePath(testthat::test_path("casos", "respostas")),
  .local_envir = testthat::teardown_env()
)

ler_casos = function(nome_do_arquivo) {
  jsonlite::fromJSON(testthat::test_path("casos", nome_do_arquivo), simplifyVector = FALSE)
}

# Uma linha da tabela no formato do JSON: data vira texto, NA vira NULL.
como_no_json = function(valor) {
  if (inherits(valor, "Date")) {
    valor = as.character(valor)
  }
  if (length(valor) == 1 && is.na(valor)) {
    return(NULL)
  }
  valor
}

# Confere, campo a campo, só os campos que o caso lista.
conferir_linha = function(tabela, posicao, esperado, rotulo) {
  for (campo in names(esperado)) {
    obtido = como_no_json(tabela[[campo]][posicao])
    expect_equal(obtido, esperado[[campo]], label = paste(rotulo, campo))
  }
}

conferir_tabela = function(tabela, esperadas, rotulo) {
  expect_identical(nrow(tabela), length(esperadas), label = paste(rotulo, "linhas"))
  for (posicao in seq_along(esperadas)) {
    conferir_linha(tabela, posicao, esperadas[[posicao]], paste(rotulo, posicao))
  }
}
