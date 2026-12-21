# Toda consulta à internet passa por aqui: o robô se identifica, espera entre
# duas consultas ao mesmo site e para de consultar um site que recusou. Nada é
# gravado em disco: a mesma consulta feita de novo na mesma sessão sai da
# memória, e some quando o R fecha. Nos testes, as respostas vêm de arquivos
# (variável EMPRESASBR_RESPOSTAS_GRAVADAS), achados pelo indice.json da pasta,
# que liga cada endereço ao arquivo e ao status.

SEGUNDOS_ENTRE_CONSULTAS_AO_MESMO_SITE = c(
  "minhareceita.org" = 1,
  # O OpenCNPJ aceita 300 por minuto.
  "api.opencnpj.org" = 0.5,
  # O CNPJ.ws público aceita 3 por minuto (cabeçalho x-ratelimit-limit).
  "publica.cnpj.ws" = 20,
  "dadosabertos.compras.gov.br" = 1,
  "certidoes-apf.apps.tcu.gov.br" = 1,
  "www.gov.br" = 1
)
SEGUNDOS_DE_ESPERA_DA_RESPOSTA = 60
TENTATIVAS = 2
SEGUNDOS_ANTES_DE_TENTAR_DE_NOVO = 2
# Site que disse "chega" (HTTP 429 ou 403) fica sem consulta por este tempo.
SEGUNDOS_DE_PAUSA_DEPOIS_DE_RECUSA = 600
NOME_DO_INDICE = "indice.json"

estado_da_rede = new.env(parent = emptyenv())
estado_da_rede$respostas_desta_sessao = list()
estado_da_rede$ultima_consulta = list()
estado_da_rede$pausado_ate = list()

robo = function() {
  paste0("empresasbr/", utils::packageVersion("empresasbr"), " (+https://github.com/biuspoly/empresasbr)")
}

erro_de_consulta = function(mensagem, classe = NULL) {
  structure(
    class = c(classe, "empresasbr_erro_consulta", "error", "condition"),
    list(message = mensagem, call = NULL)
  )
}

site_do_endereco = function(endereco) {
  sub("^https?://([^/]+).*$", "\\1", endereco)
}

ler_texto = function(arquivo, codificacao = "UTF-8") {
  linhas = readLines(arquivo, encoding = codificacao, warn = FALSE)
  paste(enc2utf8(linhas), collapse = "\n")
}

# A resposta do endereço. 200 e 404 voltam; o resto vira erro.
# codificacao: como o site escreve o texto (a lista suja do Ministério do
# Trabalho vem em latin1).
baixar = function(endereco, codificacao = "UTF-8") {
  pasta_gravadas = Sys.getenv("EMPRESASBR_RESPOSTAS_GRAVADAS")
  if (pasta_gravadas != "") {
    return(resposta_gravada(pasta_gravadas, endereco, codificacao))
  }

  ja_consultada = estado_da_rede$respostas_desta_sessao[[endereco]]
  if (!is.null(ja_consultada)) {
    return(ja_consultada)
  }

  site = site_do_endereco(endereco)
  pausado_ate = estado_da_rede$pausado_ate[[site]]
  if (!is.null(pausado_ate) && agora() < pausado_ate) {
    minutos = max(1, round((pausado_ate - agora()) / 60))
    stop(erro_de_consulta(paste0(site, " recusou consultas h\u00e1 pouco; nova tentativa em ", minutos, " min")))
  }

  esperar_a_vez_do_site(site)
  resposta = consultar_com_nova_tentativa(endereco)
  status = httr2::resp_status(resposta)
  texto = ""
  if (httr2::resp_has_body(resposta)) {
    texto = httr2::resp_body_string(resposta, encoding = codificacao)
  }
  if (status %in% c(403L, 429L)) {
    estado_da_rede$pausado_ate[[site]] = agora() + SEGUNDOS_DE_PAUSA_DEPOIS_DE_RECUSA
  }
  conferir_status(site, status)

  resposta_guardada = list(status = status, texto = texto)
  estado_da_rede$respostas_desta_sessao[[endereco]] = resposta_guardada
  resposta_guardada
}

conferir_status = function(site, status) {
  if (status == 429L) {
    stop(erro_de_consulta(paste0(site, " pediu para parar (HTTP 429: limite de consultas)")))
  }
  if (status == 403L) {
    stop(erro_de_consulta(paste0(site, " recusou a consulta (HTTP 403)")))
  }
  if (!status %in% c(200L, 404L)) {
    stop(erro_de_consulta(paste0(site, " respondeu HTTP ", status)))
  }
  invisible(TRUE)
}

resposta_gravada = function(pasta, endereco, codificacao = "UTF-8") {
  indice = jsonlite::fromJSON(file.path(pasta, NOME_DO_INDICE), simplifyVector = FALSE)
  gravada = indice[[endereco]]
  if (is.null(gravada)) {
    stop(erro_de_consulta(paste0("Resposta n\u00e3o gravada para ", endereco), "empresasbr_resposta_nao_gravada"))
  }
  texto = ""
  if (!is.null(gravada$arquivo)) {
    texto = ler_texto(file.path(pasta, gravada$arquivo), codificacao)
  }
  status = 200L
  if (!is.null(gravada$status)) {
    status = as.integer(gravada$status)
  }
  conferir_status(site_do_endereco(endereco), status)
  list(status = status, texto = texto)
}

json_da_resposta = function(resposta) {
  jsonlite::fromJSON(resposta$texto, simplifyVector = FALSE)
}

consultar_com_nova_tentativa = function(endereco) {
  pedido = httr2::request(endereco)
  pedido = httr2::req_user_agent(pedido, robo())
  pedido = httr2::req_timeout(pedido, SEGUNDOS_DE_ESPERA_DA_RESPOSTA)
  pedido = httr2::req_error(pedido, is_error = function(resposta) FALSE)
  # Erro do lado do servidor (5xx) ou sem resposta: mais uma tentativa, 2 s depois.
  pedido = httr2::req_retry(
    pedido,
    max_tries = TENTATIVAS,
    retry_on_failure = TRUE,
    is_transient = function(resposta) httr2::resp_status(resposta) >= 500,
    backoff = function(tentativa) SEGUNDOS_ANTES_DE_TENTAR_DE_NOVO
  )
  tryCatch(
    httr2::req_perform(pedido),
    error = function(erro) {
      stop(erro_de_consulta(paste0("Sem resposta de ", site_do_endereco(endereco), ": ", conditionMessage(erro))))
    }
  )
}

agora = function() {
  proc.time()[["elapsed"]]
}

esperar_a_vez_do_site = function(site) {
  intervalo = 0
  if (site %in% names(SEGUNDOS_ENTRE_CONSULTAS_AO_MESMO_SITE)) {
    intervalo = SEGUNDOS_ENTRE_CONSULTAS_AO_MESMO_SITE[[site]]
  }
  ultima = estado_da_rede$ultima_consulta[[site]]
  if (!is.null(ultima)) {
    falta = intervalo - (agora() - ultima)
    if (falta > 0) {
      Sys.sleep(falta)
    }
  }
  estado_da_rede$ultima_consulta[[site]] = agora()
}
