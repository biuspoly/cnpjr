# Os casos de casos/*.json: os mesmos que o pacote em Python confere.

test_that("CNPJ", {
  for (caso in ler_casos("cnpj.json")) {
    rotulo = paste("CNPJ", caso$cnpj)
    expect_identical(cnpj_valido(caso$cnpj), caso$valido, label = rotulo)
    esperado = caso$formatado
    if (is.null(esperado)) {
      esperado = NA_character_
    }
    expect_identical(cnpj_formatar(caso$cnpj), esperado, label = rotulo)
  }
})

test_that("empresa", {
  for (caso in ler_casos("empresa.json")) {
    rotulo = caso$descricao
    resultado = empresa(caso$cnpj, partes = unlist(caso$partes),
                        licitacoes_desde = caso$licitacoes_desde, licitacoes_ate = caso$licitacoes_ate)

    if (is.null(caso$cadastro)) {
      expect_null(resultado$cadastro, label = paste(rotulo, "cadastro"))
    } else {
      conferir_linha(resultado$cadastro, 1, caso$cadastro, paste(rotulo, "cadastro"))
    }
    if (is.null(caso$governo)) {
      expect_null(resultado$governo, label = paste(rotulo, "governo"))
    } else {
      conferir_linha(resultado$governo, 1, caso$governo, paste(rotulo, "governo"))
    }
    for (parte in c("socios", "atividades", "regime_tributario", "inscricoes_estaduais", "licitacoes", "sancoes")) {
      conferir_tabela(resultado[[parte]], caso[[parte]], paste(rotulo, parte))
    }

    expect_identical(resultado$fontes, as.character(unlist(caso$fontes)), label = paste(rotulo, "fontes"))
    expect_setequal(as.character(names(resultado$erros)), as.character(unlist(caso$erros)))
    todos_os_erros = paste(unlist(resultado$erros), collapse = " | ")
    for (trecho in caso$erro_contem) {
      expect_true(grepl(trecho, todos_os_erros, fixed = TRUE), label = paste(rotulo, trecho))
    }
    todos_os_avisos = paste(resultado$avisos, collapse = " | ")
    for (trecho in caso$aviso_contem) {
      expect_true(grepl(trecho, todos_os_avisos, fixed = TRUE), label = paste(rotulo, trecho))
    }
    expect_identical(length(resultado$avisos), as.integer(caso$quantidade_de_avisos), label = paste(rotulo, "avisos"))
  }
})
