# Sanções pelo CNPJ: listas do governo de quem foi punido ou proibido de contratar.
#
# Duas fontes, cada uma por conta própria (se uma cair, a outra vem):
# - TCU, Consulta Consolidada de Pessoa Jurídica (API pública, sem chave):
#   licitantes inidôneos do TCU, CEIS e CNEP da CGU e improbidade administrativa
#   do CNJ (CNIA). O TCU consulta cada lista na hora.
# - Ministério do Trabalho, Cadastro de Empregadores (a "lista suja" do trabalho
#   escravo): um arquivo pequeno, atualizado duas vezes por ano. A busca é pela
#   raiz do CNPJ, porque a lista traz o estabelecimento fiscalizado, que pode
#   ser uma filial.
#
# Cada lista vira uma linha: "Nada consta", "Consta" ou NA quando o sistema
# daquela lista estava fora do ar (com aviso).

ENDERECO_TCU = "https://certidoes-apf.apps.tcu.gov.br/api/rest/publico/certidoes/"
ENDERECO_LISTA_SUJA = paste0("https://www.gov.br/trabalho-e-emprego/pt-br/assuntos/inspecao-do-trabalho/",
                             "areas-de-atuacao/cadastro_de_empregadores.csv")
FONTE_TCU = "TCU"
FONTE_LISTA_SUJA = "Minist\u00e9rio do Trabalho"
NADA_CONSTA = "Nada consta"
CONSTA = "Consta"
# Tipo que o TCU devolve -> nome da lista e órgão dono dela.
LISTAS_DO_TCU = list(
  "Inid\u00f4neos" = c("Licitantes inid\u00f4neos (TCU)", "TCU"),
  "CEIS" = c("Empresas inid\u00f4neas e suspensas (CEIS)", "CGU"),
  "CNEP" = c("Empresas punidas (CNEP)", "CGU"),
  "CNIA" = c("Improbidade administrativa (CNIA)", "CNJ")
)
SITUACOES_DO_TCU = c("NADA_CONSTA" = NADA_CONSTA, "CONSTA" = CONSTA)
SISTEMA_FORA_DO_AR_NO_TCU = "SISTEMA_INDISPONIVEL"
LISTA_SUJA = "Trabalho escravo (lista suja)"
CODIFICACAO_DA_LISTA_SUJA = "latin1"
# Começo do nome de cada coluna usada (os nomes completos têm acento).
COLUNAS_DA_LISTA_SUJA = c(
  empregador = "Empregador",
  documento = "CNPJ",
  estabelecimento = "Estabelecimento",
  ano = "Ano da a",
  trabalhadores = "Trabalhadores",
  decisao = "Decis",
  inclusao = "Inclus"
)

sancoes_vazias = function() {
  data.frame(lista = character(), orgao = character(), situacao = character(), detalhe = character(),
             fonte = character(), stringsAsFactors = FALSE)
}

consultar_sancoes_tcu = function(cnpj) {
  resposta = baixar(paste0(ENDERECO_TCU, cnpj, "?seEmitirPDF=false"))
  if (resposta$status == 404L) {
    stop(erro_de_consulta("o TCU n\u00e3o achou o CNPJ"))
  }
  certidoes = json_da_resposta(resposta)$certidoes
  if (length(certidoes) == 0) {
    stop(erro_de_consulta("o TCU n\u00e3o devolveu nenhuma lista"))
  }
  avisos = character()
  linhas = list()
  for (certidao in certidoes) {
    linha = da_certidao_do_tcu(certidao)
    avisos = c(avisos, linha$aviso)
    linha$aviso = NULL
    linhas[[length(linhas) + 1]] = linha
  }
  list(resultado = juntar_linhas(linhas, sancoes_vazias()), avisos = avisos)
}

da_certidao_do_tcu = function(certidao) {
  tipo = texto_ou_na(certidao$tipo)
  if (is.na(tipo)) {
    tipo = ""
  }
  if (tipo %in% names(LISTAS_DO_TCU)) {
    lista = LISTAS_DO_TCU[[tipo]][1]
    orgao = LISTAS_DO_TCU[[tipo]][2]
  } else {
    lista = texto_ou_na(certidao$descricao)
    if (is.na(lista)) {
      lista = tipo
    }
    orgao = texto_ou_na(certidao$emissor)
    if (is.na(orgao)) {
      orgao = "TCU"
    }
  }

  codigo = texto_ou_na(certidao$situacao)
  situacao = NA_character_
  aviso = character()
  if (is.na(codigo)) {
    situacao = NA_character_
  } else if (codigo %in% names(SITUACOES_DO_TCU)) {
    situacao = unname(SITUACOES_DO_TCU[codigo])
  } else if (codigo == SISTEMA_FORA_DO_AR_NO_TCU) {
    aviso = paste0(lista, ": o sistema do ", orgao, " estava fora do ar na consulta do TCU")
  } else {
    situacao = primeira_maiuscula(gsub("_", " ", codigo, fixed = TRUE))
  }

  detalhe = texto_ou_na(certidao$observacao)
  if (identical(situacao, CONSTA) && is.na(detalhe)) {
    detalhe = texto_ou_na(certidao$linkConsultaManual)
  }
  list(lista = lista, orgao = orgao, situacao = situacao, detalhe = detalhe, fonte = FONTE_TCU, aviso = aviso)
}

consultar_lista_suja = function(cnpj) {
  resposta = baixar(ENDERECO_LISTA_SUJA, CODIFICACAO_DA_LISTA_SUJA)
  if (resposta$status == 404L) {
    stop(erro_de_consulta(paste0("a lista suja n\u00e3o est\u00e1 mais no endere\u00e7o de sempre do ",
                                 "Minist\u00e9rio do Trabalho")))
  }
  linhas = strsplit(resposta$texto, "\r?\n")[[1]]
  cabecalho = character()
  if (length(linhas) > 0) {
    cabecalho = dividir_campos(sub("^\ufeff", "", linhas[1]))
  }
  posicoes = posicoes_das_colunas(cabecalho)
  # "ZZ.ZZZ.ZZZ/": a raiz do CNPJ, do jeito que a lista escreve.
  raiz = paste0(substr(cnpj_formatar(cnpj), 1, 10), "/")

  achadas = list()
  for (linha in linhas[-1]) {
    if (!grepl(raiz, linha, fixed = TRUE)) {
      next
    }
    campos = dividir_campos(linha)
    if (length(campos) != length(cabecalho)) {
      # Um ";" dentro de um nome ou endereço desalinha as colunas: mostra a linha como veio.
      achadas[[length(achadas) + 1]] = linha_da_lista_suja(CONSTA, texto_ou_na(linha))
      next
    }
    if (!startsWith(trimws(campos[posicoes[["documento"]]]), raiz)) {
      next
    }
    achadas[[length(achadas) + 1]] = linha_da_lista_suja(CONSTA, detalhe_da_lista_suja(campos, posicoes))
  }
  if (length(achadas) == 0) {
    achadas = list(linha_da_lista_suja(NADA_CONSTA, NA_character_))
  }
  list(resultado = juntar_linhas(achadas, sancoes_vazias()), avisos = character())
}

# strsplit perde o último campo quando ele é vazio ("a;b;"); o ";" a mais o guarda.
dividir_campos = function(linha) {
  strsplit(paste0(linha, ";"), ";", fixed = TRUE)[[1]]
}

linha_da_lista_suja = function(situacao, detalhe) {
  list(lista = LISTA_SUJA, orgao = FONTE_LISTA_SUJA, situacao = situacao, detalhe = detalhe,
       fonte = FONTE_LISTA_SUJA)
}

posicoes_das_colunas = function(cabecalho) {
  posicoes = list()
  for (nome in names(COLUNAS_DA_LISTA_SUJA)) {
    comeco = COLUNAS_DA_LISTA_SUJA[[nome]]
    achou = which(startsWith(trimws(cabecalho), comeco))
    if (length(achou) == 0) {
      stop(erro_de_consulta(paste0("a lista suja mudou de formato (sumiu a coluna ", comeco, "...)")))
    }
    posicoes[[nome]] = achou[1]
  }
  posicoes
}

detalhe_da_lista_suja = function(campos, posicoes) {
  campo = function(nome) {
    valor = texto_ou_na(campos[posicoes[[nome]]])
    if (is.na(valor)) "-" else valor
  }
  paste0(campo("empregador"), ", CNPJ ", campo("documento"), "; ", campo("estabelecimento"), "; ",
         "a\u00e7\u00e3o fiscal de ", campo("ano"), ", ", campo("trabalhadores"), " trabalhadores; ",
         "decis\u00e3o em ", campo("decisao"), "; no cadastro: ", campo("inclusao"))
}
