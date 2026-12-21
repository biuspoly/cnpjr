# Pequenas arrumações de texto, data e número que todas as fontes usam.
# NULL (o null do JSON) vira NA do tipo certo, para caber numa coluna.

texto_ou_na = function(valor) {
  if (is.null(valor) || length(valor) == 0 || is.na(valor[[1]])) {
    return(NA_character_)
  }
  texto = trimws(gsub("\\s+", " ", as.character(valor[[1]])))
  if (texto == "") {
    return(NA_character_)
  }
  texto
}

data_ou_na = function(valor) {
  texto = texto_ou_na(valor)
  if (is.na(texto) || !grepl("^[0-9]{4}-[0-9]{2}-[0-9]{2}", texto)) {
    return(as.Date(NA))
  }
  as.Date(substr(texto, 1, 10))
}

so_digitos = function(valor) {
  texto = texto_ou_na(valor)
  if (is.na(texto)) {
    return(NA_character_)
  }
  digitos = gsub("[^0-9]", "", texto)
  if (digitos == "") {
    return(NA_character_)
  }
  digitos
}

# Código CNAE com 7 dígitos: 111301 (número) vira "0111301"; 0 ou vazio vira NA.
codigo_da_atividade = function(valor) {
  if (is.numeric(valor)) {
    valor = format(valor, scientific = FALSE)
  }
  digitos = so_digitos(valor)
  if (is.na(digitos) || as.numeric(digitos) == 0) {
    return(NA_character_)
  }
  paste0(strrep("0", max(0, 7 - nchar(digitos))), digitos)
}

# 120000000000 (número) ou "120000000000,00" (texto) viram 120000000000.
numero_brasileiro = function(valor) {
  if (is.null(valor) || length(valor) == 0) {
    return(NA_real_)
  }
  if (is.numeric(valor)) {
    return(as.numeric(valor))
  }
  texto = trimws(as.character(valor))
  if (is.na(texto) || texto == "") {
    return(NA_real_)
  }
  if (grepl(",", texto, fixed = TRUE)) {
    texto = gsub(".", "", texto, fixed = TRUE)
    texto = sub(",", ".", texto, fixed = TRUE)
  }
  as.numeric(texto)
}

numero_ou_na = function(valor) {
  if (is.null(valor)) {
    return(NA_real_)
  }
  as.numeric(valor)
}

inteiro_ou_na = function(valor) {
  if (is.null(valor)) {
    return(NA_integer_)
  }
  as.integer(valor)
}

logico_ou_na = function(valor) {
  if (is.null(valor) || length(valor) == 0) {
    return(NA)
  }
  as.logical(valor)
}

# Junta linhas (listas com os mesmos nomes) numa tabela; sem linhas, a tabela vazia.
juntar_linhas = function(linhas, tabela_vazia) {
  if (length(linhas) == 0) {
    return(tabela_vazia)
  }
  tabelas = lapply(linhas, function(linha) as.data.frame(linha, stringsAsFactors = FALSE))
  juntas = do.call(rbind, tabelas)
  rownames(juntas) = NULL
  juntas
}
