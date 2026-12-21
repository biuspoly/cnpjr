# Dívida ativa da União pelos dados abertos da PGFN (Procuradoria-Geral da
# Fazenda Nacional). Não há consulta por CNPJ: a PGFN publica, a cada
# trimestre, três arquivos com todas as dívidas (FGTS, previdenciária e os
# demais tributos, no "SIDA"). A função baixa os arquivos (como o PNADcIBGE
# faz com a PNAD) e procura os CNPJs lá dentro, lendo direto do zip: o SIDA
# descompactado passa de 10 GB.

ENDERECO_PGFN = "https://dadosabertos.pgfn.gov.br/"
ARQUIVO_DO_TIPO_DE_DIVIDA = c(
  sida = "Dados_abertos_Sistema_SIDA.zip",
  previdenciario = "Dados_abertos_Previdenciario.zip",
  fgts = "Dados_abertos_FGTS.zip"
)
NOME_DO_TIPO_DE_DIVIDA = c(
  sida = "Tributos federais (SIDA)",
  previdenciario = "Previdenci\u00e1ria",
  fgts = "FGTS"
)
LINHAS_LIDAS_POR_VEZ = 500000
SEGUNDOS_PARA_BAIXAR_UM_ARQUIVO = 3600

dividas_vazias = function() {
  data.frame(cpf_cnpj = character(), nome_devedor = character(), tipo_devedor = character(), uf = character(),
             unidade_responsavel = character(),
             tipo_divida = character(), receita = character(), numero_inscricao = character(),
             situacao = character(), situacao_detalhe = character(), data_inscricao = as.Date(character()),
             ajuizada = logical(), valor = numeric(), trimestre = character(), fonte = character(),
             stringsAsFactors = FALSE)
}

#' Dívida ativa da União pelo CNPJ (dados abertos da PGFN)
#'
#' Procura os CNPJs nos arquivos de dados abertos da PGFN (Procuradoria-Geral
#' da Fazenda Nacional): as dívidas com o governo federal que não foram pagas
#' e já foram inscritas em dívida ativa.
#'
#' A PGFN não tem consulta por CNPJ que um programa possa usar: ela publica, a
#' cada trimestre, três arquivos com todas as dívidas. A função baixa os
#' arquivos (como o pacote PNADcIBGE faz com a PNAD) e procura os CNPJs lá
#' dentro, sem descompactar no disco.
#'
#' - **Tamanho:** o SIDA (tributos federais) tem cerca de 1,4 GB compactado; o
#'   previdenciário, 80 MB; o FGTS, 20 MB. Ler o SIDA leva alguns minutos.
#' - **Onde ficam:** sem `pasta`, na pasta temporária do R, apagada quando o R
#'   fecha (na mesma sessão, não baixa de novo). Com `pasta`, ficam lá e não são
#'   baixados de novo nas próximas sessões.
#' - **De quando é:** a PGFN publica um arquivo novo a cada três meses, e cada
#'   um é uma foto das dívidas daquele momento. Não é a situação de hoje.
#' - **Dívida paga ou parcelada** continua aparecendo até sair o próximo
#'   arquivo: pode levar até três meses para sumir (ou para a `situacao` mudar).
#'   Do mesmo jeito, uma dívida inscrita depois da foto só aparece no próximo.
#'   Para a situação do dia, o site Dívida Aberta da PGFN
#'   (<https://www.dividaaberta.pgfn.gov.br>).
#' - **Matriz e filiais:** a dívida é da empresa, e costuma estar no CNPJ da
#'   matriz. Por isso, com `pela_raiz = TRUE`, a busca pega todos os CNPJs com
#'   os mesmos 8 primeiros caracteres; a coluna `cnpj` diz qual deles deve.
#' - **Nada encontrado** quer dizer: sem dívida ativa nos tipos consultados,
#'   naquele trimestre.
#'
#' @param cnpjs Um ou mais CNPJs, com ou sem pontuação.
#' @param ano,trimestre Qual trimestre (ex.: `ano = 2026, trimestre = 3`). Sem
#'   os dois, o mais recente; só `ano`, o último trimestre daquele ano.
#' @param tipos Quais arquivos consultar: `"sida"` (tributos federais: IRPJ,
#'   CSLL, PIS, Cofins...), `"previdenciario"` (INSS) e `"fgts"`. Deixar o
#'   `"sida"` de fora evita baixar 1,4 GB.
#' @param pasta Pasta para guardar os arquivos baixados. `NULL` (padrão): pasta
#'   temporária, apagada quando o R fecha.
#' @param pela_raiz `TRUE` (padrão): procura também a matriz e as filiais
#'   (mesmos 8 primeiros caracteres). `FALSE`: só o CNPJ exato.
#' @param corresponsaveis `TRUE`: traz também as pessoas e empresas que a PGFN
#'   responsabilizou pelas mesmas dívidas (sócios, administradores, grupo
#'   econômico), pelo número de inscrição. Lê os arquivos uma segunda vez:
#'   dobra o tempo. Padrão: `FALSE`.
#' @return Uma tabela com uma linha por dívida e devedor: `cpf_cnpj` (CNPJ do
#'   devedor sem pontuação, ou CPF mascarado como vem da PGFN, ex.:
#'   `XXX123.456XX`),
#'   `nome_devedor`, `tipo_devedor` (Principal, Corresponsável, Solidário),
#'   `uf`, `unidade_responsavel` (o escritório da PGFN que cobra), `tipo_divida`, `receita` (o tributo), `numero_inscricao`,
#'   `situacao` (ex.: Em cobrança, Benefício fiscal, Garantia, Suspenso por
#'   decisão judicial), `situacao_detalhe`, `data_inscricao`, `ajuizada`,
#'   `valor` (consolidado, em reais), `trimestre` e `fonte`.
#' @source Dados abertos da PGFN, <https://dadosabertos.pgfn.gov.br>.
#' @examples
#' \dontrun{
#' # só FGTS e previdenciária (sem baixar o SIDA, de 1,4 GB)
#' get_dividas_pgfn("00.000.000/0001-91", tipos = c("previdenciario", "fgts"))
#'
#' # tudo, guardando os arquivos para as próximas vezes
#' get_dividas_pgfn(c("00000000000191", "00000000000272"), pasta = "C:/pgfn")
#' }
#' @export
get_dividas_pgfn = function(cnpjs, ano = NULL, trimestre = NULL, tipos = c("sida", "previdenciario", "fgts"),
                            pasta = NULL, pela_raiz = TRUE, corresponsaveis = FALSE) {
  invalidos = cnpjs[!cnpj_valido(cnpjs)]
  if (length(cnpjs) == 0 || length(invalidos) > 0) {
    stop(paste0("CNPJ inv\u00e1lido: ", paste(invalidos, collapse = ", ")), call. = FALSE)
  }
  desconhecidos = setdiff(tipos, names(ARQUIVO_DO_TIPO_DE_DIVIDA))
  if (length(tipos) == 0 || length(desconhecidos) > 0) {
    stop(paste0("Tipo desconhecido: ", paste(desconhecidos, collapse = ", "), ". Use: ",
                paste(names(ARQUIVO_DO_TIPO_DE_DIVIDA), collapse = ", ")), call. = FALSE)
  }
  if (is.null(pasta)) {
    pasta = file.path(tempdir(), "empresasbr_pgfn")
  }

  nome_do_trimestre = escolher_trimestre(ano, trimestre, pasta)
  cnpjs_formatados = unique(cnpj_formatar(cnpjs))
  if (pela_raiz) {
    procurados = unique(substr(cnpjs_formatados, 1, 10))
  } else {
    procurados = cnpjs_formatados
  }

  tamanho_da_chave = nchar(procurados[[1]])
  e_do_cnpj_procurado = function(linhas) {
    substr(linhas, 1, tamanho_da_chave) %in% procurados
  }

  tabelas = list()
  tabelas_de_corresponsaveis = list()
  for (tipo in tipos) {
    endereco = paste0(ENDERECO_PGFN, nome_do_trimestre, "/", ARQUIVO_DO_TIPO_DE_DIVIDA[[tipo]])
    arquivo_zip = file.path(pasta, nome_do_trimestre, ARQUIVO_DO_TIPO_DE_DIVIDA[[tipo]])
    baixar_arquivo(endereco, arquivo_zip)
    tabelas[[tipo]] = procurar_no_zip(arquivo_zip, e_do_cnpj_procurado, tipo, nome_do_trimestre, "Procurando")

    inscricoes = unique(stats::na.omit(tabelas[[tipo]]$numero_inscricao))
    if (corresponsaveis && length(inscricoes) > 0) {
      tabelas_de_corresponsaveis[[tipo]] = procurar_corresponsaveis(arquivo_zip, inscricoes, e_do_cnpj_procurado,
                                                                    tipo, nome_do_trimestre)
    }
  }

  dividas = do.call(rbind, c(list(dividas_vazias()), unname(tabelas)))
  dividas = dividas[order(dividas$cpf_cnpj, dividas$tipo_divida, -dividas$valor, method = "radix"), ]
  if (length(tabelas_de_corresponsaveis) > 0) {
    outros = do.call(rbind, unname(tabelas_de_corresponsaveis))
    outros = outros[order(outros$tipo_divida, outros$numero_inscricao, outros$cpf_cnpj, method = "radix"), ]
    dividas = rbind(dividas, outros)
  }
  rownames(dividas) = NULL
  dividas
}

# As outras pessoas e empresas com a mesma inscrição. O número de inscrição é
# procurado no meio da linha (";numero;") e conferido campo a campo depois.
procurar_corresponsaveis = function(arquivo_zip, inscricoes, e_do_cnpj_procurado, tipo, nome_do_trimestre) {
  inscricoes_no_padrao = gsub("([][{}()+*^$|\\\\?.])", "\\\\\\1", inscricoes)
  padrao = paste0(";(", paste(inscricoes_no_padrao, collapse = "|"), ");")
  tem_a_inscricao = function(linhas) {
    grepl(padrao, linhas, perl = TRUE, useBytes = TRUE) & !e_do_cnpj_procurado(linhas)
  }
  achados = procurar_no_zip(arquivo_zip, tem_a_inscricao, tipo, nome_do_trimestre, "Procurando correspons\u00e1veis")
  achados[achados$numero_inscricao %in% inscricoes, ]
}

# "2026_trimestre_03". Sem ano e trimestre, o mais recente da página da PGFN.
escolher_trimestre = function(ano, trimestre, pasta) {
  if (!is.null(trimestre) && is.null(ano)) {
    stop("Informe o ano junto com o trimestre.", call. = FALSE)
  }
  if (!is.null(ano) && !is.null(trimestre)) {
    if (!trimestre %in% 1:4) {
      stop("trimestre deve ser 1, 2, 3 ou 4.", call. = FALSE)
    }
    return(sprintf("%d_trimestre_%02d", as.integer(ano), as.integer(trimestre)))
  }
  pagina = baixar(ENDERECO_PGFN)
  disponiveis = unique(regmatches(pagina$texto, gregexpr("[0-9]{4}_trimestre_0[1-4]", pagina$texto))[[1]])
  if (!is.null(ano)) {
    disponiveis = disponiveis[startsWith(disponiveis, paste0(ano, "_"))]
  }
  if (length(disponiveis) == 0) {
    stop("A PGFN n\u00e3o tem arquivos desse per\u00edodo.", call. = FALSE)
  }
  max(disponiveis)
}

# Baixa uma vez; se o arquivo já está na pasta, usa o que está lá. O download vai
# para um ".parcial" e só ganha o nome certo quando termina, para um download
# interrompido não passar por arquivo inteiro.
baixar_arquivo = function(endereco, destino) {
  if (file.exists(destino)) {
    return(invisible(destino))
  }
  if (Sys.getenv("EMPRESASBR_RESPOSTAS_GRAVADAS") != "") {
    stop(erro_de_consulta(paste0("Arquivo n\u00e3o gravado para ", endereco), "empresasbr_resposta_nao_gravada"))
  }
  dir.create(dirname(destino), recursive = TRUE, showWarnings = FALSE)
  parcial = paste0(destino, ".parcial")
  message("Baixando ", basename(destino), " da PGFN...")
  pedido = httr2::request(endereco)
  pedido = httr2::req_user_agent(pedido, robo())
  pedido = httr2::req_timeout(pedido, SEGUNDOS_PARA_BAIXAR_UM_ARQUIVO)
  pedido = httr2::req_error(pedido, is_error = function(resposta) FALSE)
  if (interactive()) {
    pedido = httr2::req_progress(pedido)
  }
  resposta = tryCatch(
    httr2::req_perform(pedido, path = parcial),
    error = function(erro) {
      unlink(parcial)
      stop(erro_de_consulta(paste0("Sem resposta da PGFN: ", conditionMessage(erro))))
    }
  )
  status = httr2::resp_status(resposta)
  if (status != 200L) {
    unlink(parcial)
    if (status == 404L) {
      stop(erro_de_consulta(paste0("A PGFN n\u00e3o tem este arquivo: ", endereco)))
    }
    stop(erro_de_consulta(paste0("A PGFN respondeu HTTP ", status, " para ", endereco)))
  }
  file.rename(parcial, destino)
  invisible(destino)
}

procurar_no_zip = function(arquivo_zip, filtro, tipo, nome_do_trimestre, etapa) {
  membros = utils::unzip(arquivo_zip, list = TRUE)$Name
  tabelas = list()
  for (posicao in seq_along(membros)) {
    message(etapa, " em ", NOME_DO_TIPO_DE_DIVIDA[[tipo]], " (", posicao, " de ", length(membros), ")...")
    conexao = unz(arquivo_zip, membros[[posicao]], open = "r")
    # Os arquivos vêm em latin-1. Marcar (sem converter) é mais rápido; só as
    # linhas achadas são convertidas para UTF-8.
    cabecalho = readLines(conexao, n = 1, encoding = "latin1", warn = FALSE)
    achadas = character()
    repeat {
      linhas = readLines(conexao, n = LINHAS_LIDAS_POR_VEZ, encoding = "latin1", warn = FALSE)
      if (length(linhas) == 0) {
        break
      }
      achadas = c(achadas, linhas[filtro(linhas)])
    }
    close(conexao)
    if (length(cabecalho) == 1 && length(achadas) > 0) {
      tabelas[[length(tabelas) + 1]] = linhas_para_dividas(cabecalho, achadas, tipo, nome_do_trimestre)
    }
  }
  if (length(tabelas) == 0) {
    return(dividas_vazias())
  }
  do.call(rbind, tabelas)
}

linhas_para_dividas = function(cabecalho, linhas, tipo, nome_do_trimestre) {
  colunas = strsplit(cabecalho, ";", fixed = TRUE)[[1]]
  linhas = enc2utf8(linhas)
  registros = lapply(linhas, function(linha) {
    campos = strsplit(linha, ";", fixed = TRUE)[[1]]
    # Ponto e vírgula dentro do nome do devedor: junta de volta no nome (4a coluna).
    excesso = length(campos) - length(colunas)
    if (excesso > 0) {
      campos = c(campos[1:3], paste(campos[4:(4 + excesso)], collapse = ";"), campos[(5 + excesso):length(campos)])
    }
    length(campos) = length(colunas)
    stats::setNames(as.list(campos), colunas)
  })
  campo = function(nome) {
    valores = vapply(registros, function(registro) {
      valor = registro[[nome]]
      if (is.null(valor) || is.na(valor)) NA_character_ else trimws(valor)
    }, character(1))
    valores[valores == ""] = NA_character_
    valores
  }
  receita = campo("RECEITA_PRINCIPAL")
  if (all(is.na(receita))) {
    receita = campo("TIPO_CREDITO")
  }
  data_inscricao = as.Date(campo("DATA_INSCRICAO"), format = "%d/%m/%Y")
  # A PGFN usa 01/01/1000 quando não tem a data.
  data_inscricao[!is.na(data_inscricao) & data_inscricao < as.Date("1900-01-01")] = NA
  data.frame(
    cpf_cnpj = documento_do_devedor(campo("CPF_CNPJ")),
    nome_devedor = campo("NOME_DEVEDOR"),
    tipo_devedor = vapply(campo("TIPO_DEVEDOR"), tipo_de_devedor, character(1), USE.NAMES = FALSE),
    uf = campo("UF_DEVEDOR"),
    unidade_responsavel = campo("UNIDADE_RESPONSAVEL"),
    tipo_divida = unname(NOME_DO_TIPO_DE_DIVIDA[[tipo]]),
    receita = receita,
    numero_inscricao = campo("NUMERO_INSCRICAO"),
    situacao = campo("TIPO_SITUACAO_INSCRICAO"),
    situacao_detalhe = campo("SITUACAO_INSCRICAO"),
    data_inscricao = data_inscricao,
    ajuizada = toupper(campo("INDICADOR_AJUIZADO")) == "SIM",
    valor = as.numeric(campo("VALOR_CONSOLIDADO")),
    trimestre = nome_do_trimestre,
    fonte = "PGFN, dados abertos",
    stringsAsFactors = FALSE
  )
}

# CNPJ sem pontuação; CPF fica como a PGFN publica, mascarado ("XXX123.456XX").
documento_do_devedor = function(documentos) {
  limpos = toupper(gsub(SEPARADORES, "", documentos))
  mascarados = !is.na(documentos) & startsWith(documentos, "XXX")
  limpos[mascarados] = documentos[mascarados]
  limpos
}

tipo_de_devedor = function(texto) {
  texto = toupper(texto_ou_na(texto))
  if (is.na(texto)) {
    return(NA_character_)
  }
  if (texto == "PRINCIPAL") {
    return("Principal")
  }
  if (startsWith(texto, "CORRESPONS")) {
    return("Correspons\u00e1vel")
  }
  if (startsWith(texto, "SOLID")) {
    return("Solid\u00e1rio")
  }
  primeira_maiuscula(texto)
}
