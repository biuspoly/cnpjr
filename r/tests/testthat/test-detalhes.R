# Detalhes só do R (os casos em comum ficam em test-casos.R).

test_that("v\u00e1rios CNPJs de uma vez", {
  expect_identical(cnpj_valido(c("00000000000191", "x", NA)), c(TRUE, FALSE, FALSE))
  expect_identical(cnpj_formatar(c("00000000000191", "x")), c("00.000.000/0001-91", NA))
  expect_identical(cnpj_valido(character()), logical())
})

test_that("CNPJ gerado \u00e9 v\u00e1lido e de matriz", {
  gerados = cnpj_gerar(50)
  expect_length(gerados, 50)
  expect_true(all(cnpj_valido(gerados)))
  expect_true(all(substr(gerados, 9, 12) == "0001"))
  expect_true(all(grepl("^[0-9]{14}$", gerados)))
  expect_length(cnpj_gerar(), 1)
})

test_that("CNPJ gerado alfanum\u00e9rico", {
  gerados = cnpj_gerar(50, alfanumerico = TRUE)
  expect_true(all(cnpj_valido(gerados)))
  expect_true(any(grepl("[A-Z]", substr(gerados, 1, 8))))
})

test_that("completar os d\u00edgitos bate com o exemplo da Receita", {
  expect_identical(completar_digitos("12ABC34501DE"), "12ABC34501DE35")
})

test_that("n\u00famero brasileiro", {
  expect_equal(numero_brasileiro("1.234,56"), 1234.56)
  expect_equal(numero_brasileiro(10), 10)
  expect_true(is.na(numero_brasileiro("")))
})

test_that("CNPJ inv\u00e1lido para antes da internet", {
  expect_error(empresa("00000000000192"), "CNPJ inv")
  expect_error(empresa(c("00000000000191", "00000000000191")), "CNPJ inv")
})

test_that("parte desconhecida e per\u00edodo invertido", {
  expect_error(empresa("ZZZZZZZZ000191", partes = c("cadastro", "dividas")), "Parte desconhecida")
  expect_error(empresa("ZZZZZZZZ000191", licitacoes_desde = "2026-12-01", licitacoes_ate = "2026-01-01"), "depois")
})

test_that("uma parte s\u00f3", {
  resultado = empresa("ZZZZZZZZ000191", partes = "inscricoes")
  expect_null(resultado$cadastro)
  expect_identical(nrow(resultado$inscricoes_estaduais), 2L)
  expect_identical(resultado$fontes, "CNPJ.ws")
})

test_that("endere\u00e7o n\u00e3o gravado vira erro s\u00f3 da parte", {
  # O período padrão (último ano a partir de hoje) não está gravado: a parte governo falha sozinha.
  resultado = empresa("ZZZZZZZZ000191", partes = c("inscricoes", "governo"))
  expect_true("governo" %in% names(resultado$erros))
  expect_identical(nrow(resultado$inscricoes_estaduais), 2L)
})

test_that("lista suja com ponto e v\u00edrgula a mais vem como est\u00e1", {
  texto = paste0("ID;Ano da a\u00e7\u00e3o;UF;Empregador;CNPJ/CPF;Estabelecimento;Trabalhadores;CNAE;",
                 "Decis\u00e3o;Inclus\u00e3o\r\n",
                 "1;2024;SP;ZZ LTDA;ZZ.ZZZ.ZZZ/0001-91;RUA A; FUNDOS;2;0111-3/01;01/02/2025;06/10/2025\r\n")
  local_mocked_bindings(baixar = function(endereco, codificacao = "UTF-8") list(status = 200L, texto = texto))
  linhas = consultar_lista_suja("ZZZZZZZZ000191")$resultado
  expect_identical(nrow(linhas), 1L)
  expect_identical(linhas$situacao, "Consta")
  expect_match(linhas$detalhe, "RUA A; FUNDOS", fixed = TRUE)
})

test_that("lista suja que mudou de formato vira erro", {
  local_mocked_bindings(baixar = function(endereco, codificacao = "UTF-8") {
    list(status = 200L, texto = "ID;Nome;Documento\r\n")
  })
  expect_error(consultar_lista_suja("ZZZZZZZZ000191"), "mudou de formato")
})

test_that("print mostra o essencial", {
  resultado = empresa("ZZZZZZZZ000191", licitacoes_desde = "2026-01-01", licitacoes_ate = "2026-12-31")
  saida = paste(utils::capture.output(print(resultado)), collapse = "\n")
  expect_match(saida, "ZZ.ZZZ.ZZZ/0001-91", fixed = TRUE)
  expect_match(saida, "Empresa de Pequeno Porte", fixed = TRUE)
  expect_match(saida, "3 itens", fixed = TRUE)
  expect_match(saida, "lista suja): Consta", fixed = TRUE)
})
