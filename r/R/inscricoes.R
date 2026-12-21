# Inscrições estaduais, pelo CNPJ.ws público (3 consultas por minuto).

ENDERECO_CNPJ_WS = "https://publica.cnpj.ws/cnpj/"

inscricoes_vazias = function() {
  data.frame(uf = character(), inscricao = character(), ativa = logical(),
             atualizado_em = as.Date(character()), fonte = character(), stringsAsFactors = FALSE)
}

consultar_inscricoes = function(cnpj) {
  resposta = baixar(paste0(ENDERECO_CNPJ_WS, cnpj))
  if (resposta$status == 404L) {
    return(list(
      resultado = inscricoes_vazias(),
      avisos = "CNPJ n\u00e3o encontrado no CNPJ.ws: inscri\u00e7\u00f5es estaduais ficaram vazias"
    ))
  }
  estabelecimento = json_da_resposta(resposta)$estabelecimento
  linhas = lapply(estabelecimento$inscricoes_estaduais, function(inscricao) {
    list(uf = texto_ou_na(inscricao$estado$sigla), inscricao = texto_ou_na(inscricao$inscricao_estadual),
         ativa = logico_ou_na(inscricao$ativo), atualizado_em = data_ou_na(inscricao$atualizado_em),
         fonte = "CNPJ.ws")
  })
  list(resultado = juntar_linhas(linhas, inscricoes_vazias()), avisos = character())
}
