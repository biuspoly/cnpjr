# Cadastro da Receita Federal: Minha Receita primeiro, OpenCNPJ se ela falhar.
#
# As duas leem o mesmo arquivo público que a Receita solta todo mês (dados
# abertos do CNPJ), então a resposta é a mesma, só muda o formato. O que sai
# daqui já vem no formato do empresasbr, qualquer que seja a fonte.

ENDERECO_MINHA_RECEITA = "https://minhareceita.org/"
ENDERECO_OPENCNPJ = "https://api.opencnpj.org/"
TIPO_DO_SOCIO_NA_MINHA_RECEITA = c("1" = "Pessoa Jur\u00eddica", "2" = "Pessoa F\u00edsica", "3" = "Estrangeiro")

socios_vazios = function() {
  data.frame(nome = character(), tipo = character(), qualificacao = character(),
             data_entrada = as.Date(character()), faixa_etaria = character(), documento = character(),
             fonte = character(), stringsAsFactors = FALSE)
}

atividades_vazias = function() {
  data.frame(codigo = character(), descricao = character(), principal = logical(), fonte = character(),
             stringsAsFactors = FALSE)
}

regime_vazio = function() {
  data.frame(ano = integer(), forma = character(), fonte = character(), stringsAsFactors = FALSE)
}

# NULL quando nenhuma das duas fontes conhece o CNPJ. Erro quando as duas falharam.
# Os avisos voltam junto (o R não muda a lista de quem chamou).
consultar_cadastro = function(cnpj) {
  resposta = tryCatch(baixar(paste0(ENDERECO_MINHA_RECEITA, cnpj)), empresasbr_erro_consulta = function(erro) erro)
  if (inherits(resposta, "empresasbr_erro_consulta")) {
    return(pelo_opencnpj(cnpj, paste0("Minha Receita falhou (", conditionMessage(resposta), ")")))
  }
  if (resposta$status == 404L) {
    return(pelo_opencnpj(cnpj, "CNPJ n\u00e3o encontrado no Minha Receita"))
  }
  resultado = da_minha_receita(json_da_resposta(resposta))
  resultado$avisos = character()
  resultado
}

pelo_opencnpj = function(cnpj, o_que_houve_na_minha_receita) {
  minha_receita_disse_404 = grepl("n\u00e3o encontrado", o_que_houve_na_minha_receita, fixed = TRUE)
  resposta = tryCatch(baixar(paste0(ENDERECO_OPENCNPJ, cnpj)), empresasbr_erro_consulta = function(erro) erro)
  if (inherits(resposta, "empresasbr_erro_consulta")) {
    if (minha_receita_disse_404) {
      aviso = paste0(o_que_houve_na_minha_receita, "; o OpenCNPJ falhou (", conditionMessage(resposta), ")")
      return(list(resultado = NULL, avisos = aviso))
    }
    stop(paste0(o_que_houve_na_minha_receita, "; o OpenCNPJ tamb\u00e9m falhou (", conditionMessage(resposta), ")"),
         call. = FALSE)
  }
  if (resposta$status == 404L) {
    if (minha_receita_disse_404) {
      aviso = "CNPJ n\u00e3o encontrado no cadastro da Receita (Minha Receita e OpenCNPJ)"
    } else {
      aviso = paste0(o_que_houve_na_minha_receita, "; CNPJ n\u00e3o encontrado no OpenCNPJ")
    }
    return(list(resultado = NULL, avisos = aviso))
  }
  resultado = do_opencnpj(json_da_resposta(resposta))
  resultado$avisos = c(paste0(o_que_houve_na_minha_receita, "; cadastro veio do OpenCNPJ"),
                       "Regime tribut\u00e1rio e c\u00f3digo IBGE s\u00f3 v\u00eam do Minha Receita: ficaram vazios")
  resultado
}

da_minha_receita = function(dados) {
  fonte = "Minha Receita"
  cadastro = data.frame(
    cnpj = dados$cnpj,
    razao_social = texto_ou_na(dados$razao_social),
    nome_fantasia = texto_ou_na(dados$nome_fantasia),
    matriz_ou_filial = primeira_maiuscula(dados$descricao_identificador_matriz_filial),
    situacao = primeira_maiuscula(dados$descricao_situacao_cadastral),
    data_situacao = data_ou_na(dados$data_situacao_cadastral),
    motivo_situacao = texto_ou_na(dados$descricao_motivo_situacao_cadastral),
    situacao_especial = texto_ou_na(dados$situacao_especial),
    data_situacao_especial = data_ou_na(dados$data_situacao_especial),
    data_abertura = data_ou_na(dados$data_inicio_atividade),
    natureza_juridica = texto_ou_na(dados$natureza_juridica),
    porte = porte_padronizado(dados$porte),
    capital_social = numero_brasileiro(dados$capital_social),
    atividade_principal = codigo_da_atividade(dados$cnae_fiscal),
    atividade_principal_descricao = texto_ou_na(dados$cnae_fiscal_descricao),
    tipo_logradouro = texto_ou_na(dados$descricao_tipo_de_logradouro),
    logradouro = texto_ou_na(dados$logradouro),
    numero = texto_ou_na(dados$numero),
    complemento = texto_ou_na(dados$complemento),
    bairro = texto_ou_na(dados$bairro),
    municipio = texto_ou_na(dados$municipio),
    codigo_ibge = so_digitos(format(dados$codigo_municipio_ibge, scientific = FALSE)),
    uf = texto_ou_na(dados$uf),
    cep = so_digitos(dados$cep),
    telefone = so_digitos(dados$ddd_telefone_1),
    email = email_minusculo(dados$email),
    simples = logico_ou_na(dados$opcao_pelo_simples),
    data_opcao_simples = data_ou_na(dados$data_opcao_pelo_simples),
    data_exclusao_simples = data_ou_na(dados$data_exclusao_do_simples),
    mei = logico_ou_na(dados$opcao_pelo_mei),
    data_opcao_mei = data_ou_na(dados$data_opcao_pelo_mei),
    data_exclusao_mei = data_ou_na(dados$data_exclusao_do_mei),
    fonte = fonte,
    stringsAsFactors = FALSE
  )

  linhas_de_socios = lapply(dados$qsa, function(socio) {
    tipo = NA_character_
    codigo_do_tipo = as.character(socio$identificador_de_socio)
    if (length(codigo_do_tipo) == 1 && codigo_do_tipo %in% names(TIPO_DO_SOCIO_NA_MINHA_RECEITA)) {
      tipo = unname(TIPO_DO_SOCIO_NA_MINHA_RECEITA[codigo_do_tipo])
    }
    list(nome = texto_ou_na(socio$nome_socio), tipo = tipo,
         qualificacao = texto_ou_na(socio$qualificacao_socio),
         data_entrada = data_ou_na(socio$data_entrada_sociedade),
         faixa_etaria = faixa_etaria(socio$faixa_etaria),
         documento = texto_ou_na(socio$cnpj_cpf_do_socio), fonte = fonte)
  })

  linhas_de_atividades = list()
  if (!is.na(cadastro$atividade_principal)) {
    linhas_de_atividades[[1]] = list(codigo = cadastro$atividade_principal,
                                     descricao = cadastro$atividade_principal_descricao,
                                     principal = TRUE, fonte = fonte)
  }
  for (secundaria in dados$cnaes_secundarios) {
    codigo = codigo_da_atividade(secundaria$codigo)
    if (!is.na(codigo)) {
      linhas_de_atividades[[length(linhas_de_atividades) + 1]] = list(
        codigo = codigo, descricao = texto_ou_na(secundaria$descricao), principal = FALSE, fonte = fonte
      )
    }
  }

  linhas_do_regime = lapply(dados$regime_tributario, function(linha) {
    list(ano = as.integer(linha$ano), forma = texto_ou_na(linha$forma_de_tributacao), fonte = fonte)
  })

  list(
    resultado = list(
      cadastro = cadastro,
      socios = juntar_linhas(linhas_de_socios, socios_vazios()),
      atividades = juntar_linhas(linhas_de_atividades, atividades_vazias()),
      regime_tributario = juntar_linhas(linhas_do_regime, regime_vazio())
    )
  )
}

do_opencnpj = function(dados) {
  fonte = "OpenCNPJ"
  telefone = NA_character_
  for (um_telefone in dados$telefones) {
    if (!isTRUE(um_telefone$is_fax)) {
      telefone = so_digitos(paste0(texto_ou_na(um_telefone$ddd), texto_ou_na(um_telefone$numero)))
      break
    }
  }

  principais = list()
  secundarias = list()
  for (cnae in dados$cnaes) {
    codigo = codigo_da_atividade(cnae$codigo)
    if (is.na(codigo)) {
      next
    }
    linha = list(codigo = codigo, descricao = texto_ou_na(cnae$descricao),
                 principal = isTRUE(cnae$is_principal), fonte = fonte)
    if (linha$principal) {
      principais[[length(principais) + 1]] = linha
    } else {
      secundarias[[length(secundarias) + 1]] = linha
    }
  }
  atividades = juntar_linhas(c(principais, secundarias), atividades_vazias())
  atividade_principal = NA_character_
  atividade_principal_descricao = NA_character_
  if (length(principais) > 0) {
    atividade_principal = principais[[1]]$codigo
    atividade_principal_descricao = principais[[1]]$descricao
  }

  cadastro = data.frame(
    cnpj = dados$cnpj,
    razao_social = texto_ou_na(dados$razao_social),
    nome_fantasia = texto_ou_na(dados$nome_fantasia),
    matriz_ou_filial = primeira_maiuscula(dados$matriz_filial),
    situacao = primeira_maiuscula(dados$situacao_cadastral),
    data_situacao = data_ou_na(dados$data_situacao_cadastral),
    motivo_situacao = texto_ou_na(dados$motivo_situacao_cadastral$descricao),
    situacao_especial = texto_ou_na(dados$situacao_especial),
    data_situacao_especial = data_ou_na(dados$data_situacao_especial),
    data_abertura = data_ou_na(dados$data_inicio_atividade),
    natureza_juridica = texto_ou_na(dados$natureza_juridica),
    porte = porte_padronizado(dados$porte_empresa),
    capital_social = numero_brasileiro(dados$capital_social),
    atividade_principal = atividade_principal,
    atividade_principal_descricao = atividade_principal_descricao,
    tipo_logradouro = texto_ou_na(dados$tipo_logradouro),
    logradouro = texto_ou_na(dados$logradouro),
    numero = texto_ou_na(dados$numero),
    complemento = texto_ou_na(dados$complemento),
    bairro = texto_ou_na(dados$bairro),
    municipio = texto_ou_na(dados$municipio),
    # O OpenCNPJ só traz o código de município da Receita (outro número, não o do IBGE).
    codigo_ibge = NA_character_,
    uf = texto_ou_na(dados$uf),
    cep = so_digitos(dados$cep),
    telefone = telefone,
    email = email_minusculo(dados$email),
    simples = sim_ou_nao(dados$opcao_simples),
    data_opcao_simples = data_ou_na(dados$data_opcao_simples),
    data_exclusao_simples = data_ou_na(dados$data_exclusao_simples),
    mei = sim_ou_nao(dados$opcao_mei),
    data_opcao_mei = data_ou_na(dados$data_opcao_mei),
    data_exclusao_mei = data_ou_na(dados$data_exclusao_mei),
    fonte = fonte,
    stringsAsFactors = FALSE
  )

  linhas_de_socios = lapply(dados$QSA, function(socio) {
    list(nome = texto_ou_na(socio$nome_socio), tipo = texto_ou_na(socio$identificador_socio),
         qualificacao = texto_ou_na(socio$qualificacao_socio),
         data_entrada = data_ou_na(socio$data_entrada_sociedade),
         faixa_etaria = faixa_etaria(socio$faixa_etaria),
         documento = texto_ou_na(socio$cnpj_cpf_socio), fonte = fonte)
  })

  list(
    resultado = list(
      cadastro = cadastro,
      socios = juntar_linhas(linhas_de_socios, socios_vazios()),
      atividades = atividades,
      regime_tributario = regime_vazio()
    )
  )
}

# Cada fonte escreve o porte de um jeito ("MICRO EMPRESA", "Microempresa (ME)"...).
porte_padronizado = function(texto) {
  texto = tolower(texto_ou_na(texto))
  if (is.na(texto)) {
    return(NA_character_)
  }
  if (grepl("micro", texto, fixed = TRUE)) {
    return("Microempresa")
  }
  if (grepl("pequeno", texto, fixed = TRUE)) {
    return("Empresa de Pequeno Porte")
  }
  if (grepl("demais", texto, fixed = TRUE)) {
    return("Demais")
  }
  "N\u00e3o informado"
}

primeira_maiuscula = function(texto) {
  texto = texto_ou_na(texto)
  if (is.na(texto)) {
    return(NA_character_)
  }
  paste0(toupper(substr(texto, 1, 1)), tolower(substr(texto, 2, nchar(texto))))
}

faixa_etaria = function(texto) {
  sub("^Entre ", "", texto_ou_na(texto))
}

email_minusculo = function(texto) {
  tolower(texto_ou_na(texto))
}

sim_ou_nao = function(texto) {
  texto = toupper(texto_ou_na(texto))
  if (is.na(texto)) {
    return(NA)
  }
  if (texto %in% c("S", "SIM")) {
    return(TRUE)
  }
  if (texto %in% c("N", "NAO", "N\u00c3O")) {
    return(FALSE)
  }
  NA
}
