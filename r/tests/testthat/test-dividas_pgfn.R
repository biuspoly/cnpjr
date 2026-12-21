# get_dividas_pgfn() com os zips de teste (casos/pgfn), no formato da PGFN.

pasta_de_teste = function() {
  normalizePath(testthat::test_path("casos", "pgfn"))
}

test_that("pela raiz: acha a matriz e a filial, em todos os tipos", {
  dividas = suppressMessages(get_dividas_pgfn("ZZ.ZZZ.ZZZ/0002-72", ano = 2026, trimestre = 3,
                                              pasta = pasta_de_teste()))
  expect_identical(dividas$cpf_cnpj, c("ZZZZZZZZ000191", "ZZZZZZZZ000191", "ZZZZZZZZ000272"))
  expect_identical(dividas$tipo_divida, c("Previdenci\u00e1ria", "Tributos federais (SIDA)", "Tributos federais (SIDA)"))
  expect_equal(dividas$valor, c(999.99, 12345.67, 500))
  expect_identical(dividas$receita[1:2], c("CONTRIBUICOES PREVIDENCIARIAS", "Receita da d\u00edvida ativa - COFINS"))
  expect_identical(dividas$situacao, c("Garantia", "Em cobran\u00e7a", "Benef\u00edcio fiscal"))
  expect_identical(dividas$ajuizada, c(FALSE, TRUE, FALSE))
  expect_identical(dividas$tipo_devedor, c("Principal", "Principal", "Principal"))
  expect_identical(dividas$unidade_responsavel, c("SAO PAULO", "SAO PAULO", "RIO DE JANEIRO"))
  expect_identical(as.character(dividas$data_inscricao), c("2019-10-10", "2021-03-15", NA))
  expect_identical(dividas$nome_devedor[3], "ZZ COM\u00c9RCIO; FILIAL DE TESTE LTDA")
  expect_identical(unique(dividas$trimestre), "2026_trimestre_03")
})

test_that("correspons\u00e1veis pela mesma inscri\u00e7\u00e3o v\u00eam depois", {
  dividas = suppressMessages(get_dividas_pgfn("ZZZZZZZZ000191", ano = 2026, trimestre = 3,
                                              pasta = pasta_de_teste(), corresponsaveis = TRUE))
  expect_identical(dividas$cpf_cnpj, c("ZZZZZZZZ000191", "ZZZZZZZZ000191", "ZZZZZZZZ000272", "XXX000.000XX"))
  expect_identical(dividas$tipo_devedor[4], "Correspons\u00e1vel")
  expect_identical(dividas$nome_devedor[4], "FULANA ZZ DE TESTE")
  expect_identical(dividas$numero_inscricao[4], "8000000000001")
})

test_that("CNPJ exato, sem a raiz", {
  dividas = suppressMessages(get_dividas_pgfn("ZZZZZZZZ000272", ano = 2026, trimestre = 3,
                                              pasta = pasta_de_teste(), pela_raiz = FALSE))
  expect_identical(dividas$cpf_cnpj, "ZZZZZZZZ000272")
})

test_that("sem ano e trimestre, usa o mais recente da PGFN", {
  dividas = suppressMessages(get_dividas_pgfn("ZZZZZZZY000147", pasta = pasta_de_teste()))
  expect_identical(dividas$tipo_divida, c("FGTS", "Tributos federais (SIDA)"))
  expect_identical(unique(dividas$trimestre), "2026_trimestre_03")
})

test_that("s\u00f3 alguns tipos", {
  dividas = suppressMessages(get_dividas_pgfn("ZZZZZZZY000147", ano = 2026, trimestre = 3, tipos = "fgts",
                                              pasta = pasta_de_teste()))
  expect_identical(dividas$tipo_divida, "FGTS")
})

test_that("sem d\u00edvida: tabela vazia com as colunas", {
  dividas = suppressMessages(get_dividas_pgfn("ZZZZZZZX000100", ano = 2026, trimestre = 3,
                                              pasta = pasta_de_teste()))
  expect_identical(nrow(dividas), 0L)
  expect_true(all(c("cpf_cnpj", "valor", "situacao", "trimestre") %in% names(dividas)))
})

test_that("erros antes de baixar", {
  expect_error(get_dividas_pgfn("00000000000192"), "CNPJ inv")
  expect_error(get_dividas_pgfn("ZZZZZZZZ000191", tipos = "icms"), "Tipo desconhecido")
  expect_error(get_dividas_pgfn("ZZZZZZZZ000191", trimestre = 2), "ano junto")
  expect_error(get_dividas_pgfn("ZZZZZZZZ000191", ano = 2026, trimestre = 5), "trimestre deve")
})

test_that("arquivo que n\u00e3o est\u00e1 na pasta, nos testes, n\u00e3o vai \u00e0 internet", {
  expect_error(suppressMessages(get_dividas_pgfn("ZZZZZZZZ000191", ano = 2025, trimestre = 4,
                                                 pasta = pasta_de_teste())), "n\u00e3o gravado")
})
