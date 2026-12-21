PARTES = c("cadastro", "inscricoes", "governo", "sancoes")
DIAS_DE_LICITACOES_POR_PADRAO = 365
SOCIOS_MOSTRADOS = 10

#' Tudo o que se acha de graça pelo CNPJ
#'
#' Cadastro da Receita Federal, sócios, atividades (CNAE), regime tributário,
#' inscrições estaduais, cadastro de fornecedor do governo federal, itens
#' ganhos em licitações e sanções, numa resposta só.
#'
#' Cada parte é consultada por conta própria. Se uma fonte cai, aquela parte
#' vem vazia, com o motivo em `erros`, e as outras partes vêm normalmente. O
#' cadastro vem do Minha Receita; se ele falhar, do OpenCNPJ (as duas leem o
#' mesmo arquivo público da Receita), com um aviso. O código IBGE do município
#' só vem do Minha Receita.
#'
#' As sanções vêm de duas fontes. A primeira é a Consulta Consolidada de Pessoa
#' Jurídica do TCU, que confere na hora a lista de licitantes inidôneos do TCU,
#' o CEIS e o CNEP da CGU e o cadastro de improbidade do CNJ (CNIA). A segunda
#' é o Cadastro de Empregadores do Ministério do Trabalho (a "lista suja" do
#' trabalho escravo), atualizado duas vezes por ano. Na lista suja a busca é
#' pela raiz do CNPJ, porque ela traz o estabelecimento fiscalizado, que pode
#' ser uma filial.
#'
#' @param cnpj Um CNPJ, com ou sem pontuação (aceita o CNPJ com letras).
#' @param partes Quais consultas fazer: `"cadastro"` (Receita: cadastro,
#'   sócios, atividades e regime tributário), `"inscricoes"` (inscrições
#'   estaduais), `"governo"` (fornecedor e licitações do governo federal) e
#'   `"sancoes"` (TCU, CGU, CNJ e lista suja do trabalho escravo).
#' @param licitacoes_desde,licitacoes_ate Período das licitações ganhas
#'   (`Date` ou texto `"AAAA-MM-DD"`). Padrão: o último ano.
#' @return Uma lista da classe `empresasbr_empresa` com `cnpj`, `cadastro`
#'   (uma linha, ou `NULL` se o CNPJ não foi encontrado), `socios`,
#'   `atividades`, `regime_tributario`, `inscricoes_estaduais`, `governo`
#'   (uma linha, ou `NULL` se não é fornecedor), `licitacoes`, `sancoes` (uma
#'   linha por lista, com `situacao` "Nada consta", "Consta" ou `NA` quando o
#'   sistema da lista estava fora do ar), `fontes`, `erros` (parte que falhou
#'   e o motivo) e `avisos`.
#' @examples
#' \dontrun{
#' banco = empresa("00.000.000/0001-91")
#' banco
#' banco$socios
#' banco$sancoes
#' }
#' @export
empresa = function(cnpj, partes = PARTES, licitacoes_desde = NULL, licitacoes_ate = NULL) {
  if (length(cnpj) != 1 || !cnpj_valido(cnpj)) {
    stop(paste0("CNPJ inv\u00e1lido: ", paste(cnpj, collapse = ", ")), call. = FALSE)
  }
  desconhecidas = setdiff(partes, PARTES)
  if (length(desconhecidas) > 0) {
    stop(paste0("Parte desconhecida: ", paste(desconhecidas, collapse = ", "), ". Use: ",
                paste(PARTES, collapse = ", ")), call. = FALSE)
  }
  if (is.null(licitacoes_ate)) {
    licitacoes_ate = Sys.Date()
  }
  licitacoes_ate = as.Date(licitacoes_ate)
  if (is.null(licitacoes_desde)) {
    licitacoes_desde = licitacoes_ate - DIAS_DE_LICITACOES_POR_PADRAO
  }
  licitacoes_desde = as.Date(licitacoes_desde)
  if (licitacoes_desde > licitacoes_ate) {
    stop("licitacoes_desde \u00e9 depois de licitacoes_ate", call. = FALSE)
  }

  resposta = list(
    cnpj = cnpj_limpo(cnpj),
    cadastro = NULL,
    socios = socios_vazios(),
    atividades = atividades_vazias(),
    regime_tributario = regime_vazio(),
    inscricoes_estaduais = inscricoes_vazias(),
    governo = NULL,
    licitacoes = licitacoes_vazias(),
    sancoes = sancoes_vazias(),
    fontes = character(),
    erros = list(),
    avisos = character()
  )

  if ("cadastro" %in% partes) {
    consulta = tentar(consultar_cadastro(resposta$cnpj))
    if (inherits(consulta, "error")) {
      resposta$erros$cadastro = conditionMessage(consulta)
    } else {
      resposta$avisos = c(resposta$avisos, consulta$avisos)
      if (!is.null(consulta$resultado)) {
        resposta$cadastro = consulta$resultado$cadastro
        resposta$socios = consulta$resultado$socios
        resposta$atividades = consulta$resultado$atividades
        resposta$regime_tributario = consulta$resultado$regime_tributario
        resposta$fontes = union(resposta$fontes, resposta$cadastro$fonte)
      }
    }
  }

  if ("inscricoes" %in% partes) {
    consulta = tentar(consultar_inscricoes(resposta$cnpj))
    if (inherits(consulta, "error")) {
      resposta$erros$inscricoes = conditionMessage(consulta)
    } else {
      resposta$avisos = c(resposta$avisos, consulta$avisos)
      resposta$inscricoes_estaduais = consulta$resultado
      resposta$fontes = union(resposta$fontes, "CNPJ.ws")
    }
  }

  if ("governo" %in% partes) {
    consulta = tentar({
      fornecedor = consultar_fornecedor(resposta$cnpj)
      licitacoes = consultar_licitacoes(resposta$cnpj, licitacoes_desde, licitacoes_ate)
      list(fornecedor = fornecedor, licitacoes = licitacoes)
    })
    if (inherits(consulta, "error")) {
      resposta$erros$governo = conditionMessage(consulta)
    } else {
      resposta$avisos = c(resposta$avisos, consulta$fornecedor$avisos, consulta$licitacoes$avisos)
      resposta$governo = consulta$fornecedor$resultado
      resposta$licitacoes = consulta$licitacoes$resultado
      resposta$fontes = union(resposta$fontes, FONTE_DO_GOVERNO)
    }
  }

  if ("sancoes" %in% partes) {
    # As duas fontes são independentes: se uma cai, a outra ainda vem.
    falhas = character()
    consultas = list(list(fonte = FONTE_TCU, consultar = consultar_sancoes_tcu),
                     list(fonte = FONTE_LISTA_SUJA, consultar = consultar_lista_suja))
    for (uma in consultas) {
      consulta = tentar(uma$consultar(resposta$cnpj))
      if (inherits(consulta, "error")) {
        falhas = c(falhas, paste0(uma$fonte, ": ", conditionMessage(consulta)))
      } else {
        resposta$avisos = c(resposta$avisos, consulta$avisos)
        resposta$sancoes = rbind(resposta$sancoes, consulta$resultado)
        resposta$fontes = union(resposta$fontes, uma$fonte)
      }
    }
    if (length(falhas) > 0) {
      resposta$erros$sancoes = paste(falhas, collapse = "; ")
    }
  }

  structure(resposta, class = "empresasbr_empresa")
}

# Uma parte que quebra não derruba as outras: o erro vira valor.
tentar = function(expressao) {
  tryCatch(expressao, error = function(erro) erro)
}

#' @export
print.empresasbr_empresa = function(x, ...) {
  cat("=== ", cnpj_formatar(x$cnpj), "\n", sep = "")
  cadastro = x$cadastro
  if (!is.null(cadastro)) {
    linha_do_print("raz\u00e3o social", cadastro$razao_social)
    linha_do_print("nome fantasia", cadastro$nome_fantasia)
    linha_do_print("situa\u00e7\u00e3o", paste0(ou_traco(cadastro$situacao), " desde ", ou_traco(cadastro$data_situacao)))
    if (!is.na(cadastro$situacao_especial)) {
      linha_do_print("situa\u00e7\u00e3o especial", paste0(cadastro$situacao_especial, " desde ",
                                                          ou_traco(cadastro$data_situacao_especial)))
    }
    linha_do_print("aberta em", paste0(ou_traco(cadastro$data_abertura), "  (", ou_traco(cadastro$matriz_ou_filial), ")"))
    linha_do_print("natureza jur\u00eddica", cadastro$natureza_juridica)
    linha_do_print("porte", paste0(ou_traco(cadastro$porte), "  capital ", em_reais(cadastro$capital_social)))
    linha_do_print("Simples / MEI", paste0(sim_ou_nao_texto(cadastro$simples), " / ", sim_ou_nao_texto(cadastro$mei)))
    endereco = c(cadastro$tipo_logradouro, cadastro$logradouro, cadastro$numero, cadastro$complemento,
                 cadastro$bairro, cadastro$municipio, cadastro$uf, cadastro$cep)
    linha_do_print("endere\u00e7o", paste(endereco[!is.na(endereco)], collapse = ", "))
    linha_do_print("telefone / e-mail", paste0(ou_traco(cadastro$telefone), " / ", ou_traco(cadastro$email)))
    linha_do_print("fonte do cadastro", cadastro$fonte)
  }
  for (posicao in seq_len(nrow(x$atividades))) {
    marca = if (x$atividades$principal[posicao]) "principal " else "secund\u00e1ria"
    cat("atividade ", marca, ": ", x$atividades$codigo[posicao], "  ", ou_traco(x$atividades$descricao[posicao]),
        "\n", sep = "")
  }
  for (posicao in seq_len(min(nrow(x$socios), SOCIOS_MOSTRADOS))) {
    cat("s\u00f3cio: ", x$socios$nome[posicao], "  (", ou_traco(x$socios$qualificacao[posicao]), ", desde ",
        ou_traco(x$socios$data_entrada[posicao]), ")\n", sep = "")
  }
  if (nrow(x$socios) > SOCIOS_MOSTRADOS) {
    cat("... e mais ", nrow(x$socios) - SOCIOS_MOSTRADOS, " s\u00f3cios\n", sep = "")
  }
  for (posicao in seq_len(nrow(x$inscricoes_estaduais))) {
    situacao = if (isTRUE(x$inscricoes_estaduais$ativa[posicao])) "ativa" else "inativa"
    cat("inscri\u00e7\u00e3o estadual ", x$inscricoes_estaduais$uf[posicao], ": ",
        x$inscricoes_estaduais$inscricao[posicao], " (", situacao, ")\n", sep = "")
  }
  if (!is.null(x$governo)) {
    linhas = x$governo$linhas_fornecimento
    if (is.na(linhas)) {
      linhas = "sem linhas de fornecimento"
    }
    cat("fornecedor do governo: habilitado ", sim_ou_nao_texto(x$governo$habilitado), "; ", linhas, "\n", sep = "")
  }
  if (nrow(x$licitacoes) > 0) {
    total = sum(x$licitacoes$valor_total, na.rm = TRUE)
    cat("licita\u00e7\u00f5es ganhas (14.133): ", nrow(x$licitacoes), " itens, ", em_reais(total), "\n", sep = "")
  }
  for (posicao in seq_len(nrow(x$sancoes))) {
    situacao = x$sancoes$situacao[posicao]
    if (is.na(situacao)) {
      situacao = "sem resposta"
    }
    detalhe = ""
    if (!is.na(x$sancoes$detalhe[posicao])) {
      detalhe = paste0("  (", x$sancoes$detalhe[posicao], ")")
    }
    cat("san\u00e7\u00e3o, ", x$sancoes$lista[posicao], ": ", situacao, detalhe, "\n", sep = "")
  }
  for (aviso in x$avisos) {
    cat("aviso: ", aviso, "\n", sep = "")
  }
  for (parte in names(x$erros)) {
    cat("erro em ", parte, ": ", x$erros[[parte]], "\n", sep = "")
  }
  invisible(x)
}

linha_do_print = function(rotulo, valor) {
  cat(formatC(paste0(rotulo, ":"), width = -21), ou_traco(valor), "\n", sep = "")
}

ou_traco = function(valor) {
  if (length(valor) == 0 || is.na(valor)) {
    return("-")
  }
  as.character(valor)
}

sim_ou_nao_texto = function(valor) {
  if (length(valor) == 0 || is.na(valor)) {
    return("-")
  }
  if (valor) "sim" else "n\u00e3o"
}

em_reais = function(valor) {
  if (length(valor) == 0 || is.na(valor)) {
    return("-")
  }
  paste0("R$ ", formatC(valor, format = "f", digits = 2, big.mark = ".", decimal.mark = ","))
}
