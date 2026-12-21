# Conferência e formatação do CNPJ, inclusive o alfanumérico (com letras).
#
# Desde julho de 2026 a Receita Federal dá CNPJ com letras nas 12 primeiras
# posições (IN RFB 2.229/2024); os 2 dígitos verificadores continuam números. A
# conta é a mesma de sempre, com cada caractere valendo o código ASCII menos 48
# (o "0" vale 0, o "9" vale 9, o "A" vale 17, o "Z" vale 42).

PESOS_DO_PRIMEIRO_DIGITO = c(5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2)
PESOS_DO_SEGUNDO_DIGITO = c(6, 5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2)
FORMATO_DO_CNPJ = "^[A-Z0-9]{12}[0-9]{2}$"
SEPARADORES = "[./[:space:]-]"

cnpj_limpo = function(cnpj) {
  if (is.null(cnpj) || is.na(cnpj)) {
    return("")
  }
  toupper(gsub(SEPARADORES, "", cnpj))
}

digito_do_cnpj = function(base, pesos) {
  valores = utf8ToInt(base) - 48
  resto = sum(valores * pesos) %% 11
  if (resto < 2) {
    return("0")
  }
  as.character(11 - resto)
}

um_cnpj_valido = function(cnpj) {
  limpo = cnpj_limpo(cnpj)
  if (!grepl(FORMATO_DO_CNPJ, limpo)) {
    return(FALSE)
  }
  # Todos os caracteres iguais ("00000000000000") passa na conta, mas não é CNPJ.
  if (length(unique(strsplit(limpo, "")[[1]])) == 1) {
    return(FALSE)
  }
  base = substr(limpo, 1, 12)
  primeiro = digito_do_cnpj(base, PESOS_DO_PRIMEIRO_DIGITO)
  segundo = digito_do_cnpj(paste0(base, primeiro), PESOS_DO_SEGUNDO_DIGITO)
  substr(limpo, 13, 14) == paste0(primeiro, segundo)
}

#' Confere o CNPJ
#'
#' Confere os dígitos verificadores. Aceita com ou sem pontuação, e o CNPJ
#' alfanumérico (com letras nas 12 primeiras posições), que a Receita Federal
#' dá desde julho de 2026.
#'
#' @param cnpjs Um ou mais CNPJs (texto).
#' @return Um lógico para cada CNPJ.
#' @examples
#' cnpj_valido(c("00.000.000/0001-91", "12.ABC.345/01DE-35", "00000000000192"))
#' @export
cnpj_valido = function(cnpjs) {
  if (length(cnpjs) == 0) {
    return(logical())
  }
  vapply(cnpjs, um_cnpj_valido, logical(1), USE.NAMES = FALSE)
}

um_cnpj_formatado = function(cnpj) {
  limpo = cnpj_limpo(cnpj)
  if (!grepl(FORMATO_DO_CNPJ, limpo)) {
    return(NA_character_)
  }
  paste0(substr(limpo, 1, 2), ".", substr(limpo, 3, 5), ".", substr(limpo, 6, 8), "/",
         substr(limpo, 9, 12), "-", substr(limpo, 13, 14))
}

#' Formata o CNPJ
#'
#' `00000000000191` vira `00.000.000/0001-91`. O que não tem forma de CNPJ
#' vira `NA`. Não confere os dígitos (para isso, [cnpj_valido()]).
#'
#' @param cnpjs Um ou mais CNPJs (texto).
#' @return Texto, um para cada CNPJ.
#' @examples
#' cnpj_formatar(c("00000000000191", "12abc34501de35", "1234"))
#' @export
cnpj_formatar = function(cnpjs) {
  if (length(cnpjs) == 0) {
    return(character())
  }
  vapply(cnpjs, um_cnpj_formatado, character(1), USE.NAMES = FALSE)
}

#' Gera CNPJs falsos, para teste
#'
#' CNPJs com os dígitos verificadores certos, para testar um sistema, uma
#' planilha ou um formulário. São de matriz (`0001` depois da raiz) e vêm sem
#' pontuação (para pontuar, [cnpj_formatar()]).
#'
#' Um CNPJ gerado pode, por acaso, ser o de uma empresa de verdade: não use em
#' nada que vá para fora. Para repetir os mesmos CNPJs, chame `set.seed()` antes.
#'
#' @param quantidade Quantos CNPJs gerar.
#' @param alfanumerico `TRUE`: a raiz (os 8 primeiros caracteres) com letras e
#'   números, como o CNPJ que a Receita dá desde julho de 2026. Padrão: `FALSE`
#'   (só números).
#' @return Texto, um CNPJ para cada `quantidade`.
#' @examples
#' cnpj_gerar(3)
#' cnpj_formatar(cnpj_gerar(alfanumerico = TRUE))
#' @export
cnpj_gerar = function(quantidade = 1, alfanumerico = FALSE) {
  if (alfanumerico) {
    caracteres = c(0:9, LETTERS)
  } else {
    caracteres = 0:9
  }
  gerados = character(quantidade)
  for (posicao in seq_len(quantidade)) {
    raiz = paste(sample(caracteres, 8, replace = TRUE), collapse = "")
    gerados[posicao] = completar_digitos(paste0(raiz, "0001"))
  }
  gerados
}

# Os 12 primeiros caracteres mais os 2 dígitos certos (uso interno e nos testes).
completar_digitos = function(base) {
  limpo = substr(cnpj_limpo(base), 1, 12)
  primeiro = digito_do_cnpj(limpo, PESOS_DO_PRIMEIRO_DIGITO)
  paste0(limpo, primeiro, digito_do_cnpj(paste0(limpo, primeiro), PESOS_DO_SEGUNDO_DIGITO))
}
