#' empresasbr: tudo o que se acha de graça pelo CNPJ
#'
#' Confere e formata o CNPJ (inclusive o alfanumérico, com letras) e reúne,
#' numa consulta só, o cadastro da Receita Federal, os sócios, as atividades,
#' as inscrições estaduais, as vendas ao governo federal e as sanções de uma empresa. A
#' versão em Python tem as mesmas funções, com os mesmos nomes, e passa pelos
#' mesmos casos de teste.
#'
#' @section De onde vêm os dados:
#' Tudo é consultado na hora; nada vem dentro do pacote. A exceção é
#' [get_dividas_pgfn()], que baixa os arquivos da PGFN (veja a ajuda dela).
#'
#' | Informação | Fonte | Observação |
#' |---|---|---|
#' | Cadastro, sócios, atividades, regime tributário, código IBGE | Minha Receita (<https://minhareceita.org>) | lê os dados abertos do CNPJ que a Receita Federal publica todo mês |
#' | O mesmo, quando o Minha Receita falha | OpenCNPJ (<https://opencnpj.org>) | mesmos dados abertos; não traz o regime tributário nem o código IBGE |
#' | Inscrições estaduais | CNPJ.ws público (publica.cnpj.ws) | 3 consultas por minuto |
#' | Fornecedor do governo federal e licitações ganhas (Lei 14.133) | Compras.gov.br, dados abertos (<https://dadosabertos.compras.gov.br>) | licitações da lei antiga (8.666) não entram |
#' | Sanções: licitantes inidôneos (TCU), CEIS e CNEP (CGU), improbidade (CNJ) | TCU, Consulta Consolidada de Pessoa Jurídica (<https://certidoes-apf.apps.tcu.gov.br>) | API pública, sem chave; o TCU consulta cada lista na hora |
#' | Trabalho escravo (lista suja) | Ministério do Trabalho, Cadastro de Empregadores (<https://www.gov.br/trabalho-e-emprego>) | arquivo atualizado duas vezes por ano; busca pela raiz do CNPJ |
#' | Dívida ativa da União ([get_dividas_pgfn()]) | PGFN, dados abertos (<https://dadosabertos.pgfn.gov.br>) | arquivos trimestrais; a função baixa e procura dentro |
#'
#' Os dados abertos da Receita saem uma vez por mês: mudança recente na
#' empresa pode ainda não aparecer. CPF de sócio vem mascarado na origem.
#'
#' Nada é gravado em disco, fora os arquivos da PGFN de [get_dividas_pgfn()]
#' (na pasta temporária do R, ou onde você pedir). A mesma consulta feita de
#' novo na mesma sessão do R não volta à internet.
#'
#' @section Boa conduta com os sites:
#' O pacote se identifica (`empresasbr/<versão>` e o endereço do
#' repositório), espera entre duas consultas ao mesmo site (20 segundos no
#' CNPJ.ws, que aceita 3 por minuto; 1 segundo no Minha Receita, no
#' Compras.gov.br, no TCU e no gov.br; meio segundo no OpenCNPJ) e, quando um
#' site recusa (limite
#' de consultas), fica 10 minutos sem consultá-lo. Não passa por captcha nem
#' por login.
#'
#' @section Variáveis de ambiente:
#' - `EMPRESASBR_RESPOSTAS_GRAVADAS`: usada pelos testes, lê as respostas de
#'   uma pasta em vez de ir à internet.
#'
#' @keywords internal
"_PACKAGE"
