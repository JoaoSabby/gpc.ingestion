#' @title Teste 06: releitura de TXT em CP1252 preservando o numero da linha
#' @usage Rscript testes/06_cp1252_encodings.R
#' @description Confirma que o DuckDB le um TXT em CP1252, com acentos corretos, e mantem o numero de cada linha para a auditoria.
#' @details
#' Fluxo logico:
#' 1. Cria um TXT em CP1252 com 5 linhas, com acentos em duas delas.
#' 2. Le o arquivo com read_csv(encoding = 'CP1252') e gera o numero da linha com row_number().
#' 3. Confere a contagem de linhas, os acentos e o numero da linha de cada registro.
#' 4. Remove a pasta temporaria.
#'
#' Funcoes chamadas:
#' - DuckdbGetQuery() (gpc.gerais/Funcoes)
#' - DuckdbConnection() (gpc.gerais/Funcoes), chamada internamente por DuckdbGetQuery()
#' @returns invisible(TRUE) quando o teste passa; erro quando falha.
#' @seealso 05_oraduck_copy.R, 07_uuidv7.R
#' @references plano_producao.md, secao 13, item 5

# Pasta das funcoes reutilizaveis (gpc.gerais); pode ser trocada por variavel de ambiente
v_dir_gerais <- Sys.getenv("R_DIR_GERAIS", "/soft/bdq/link/ufrgs/gpc.gerais/Funcoes")

# Carrega a funcao de consulta usada pelo teste
source(file.path(v_dir_gerais, "DuckdbConnection.R"))
source(file.path(v_dir_gerais, "DuckdbGetQuery.R"))

# Pasta temporaria e caminho do TXT de teste
v_dir_teste <- tempfile("cp1252_teste_")
dir.create(v_dir_teste)
v_txt <- file.path(v_dir_teste, "tstcp1252.txt")

# Cinco linhas; a 2 e a 4 tem acentos
v_linhas <- c("1;Conta", "2;Ação", "3;Conta", "4;Cartão", "5;Conta")

# Grava o arquivo em CP1252, como o layout de origem
writeLines(iconv(v_linhas, from = "UTF-8", to = "CP1252"), v_txt, useBytes = TRUE)

# Caminho com barras normais para a consulta
v_caminho <- gsub("\\\\", "/", v_txt)

# Le em CP1252 e gera o numero da linha de cada registro
v_res <- DuckdbGetQuery(sprintf(paste0(
  "SELECT row_number() OVER () AS LINHA, CHAVE, DESCRICAO ",
  "FROM read_csv('%s', delim = ';', header = false, ",
  "names = ['CHAVE', 'DESCRICAO'], encoding = 'CP1252')"
), v_caminho))

# Remove a pasta temporaria
unlink(v_dir_teste, recursive = TRUE)

# Criterios: 5 linhas, numero de linha sequencial e acentos corretos nas linhas 2 e 4
v_ok <- nrow(v_res) == 5L &&
  identical(as.integer(v_res$LINHA), 1:5) &&
  v_res$DESCRICAO[2] == "Ação" &&
  v_res$DESCRICAO[4] == "Cartão"

# Encerra com erro indicando o que veio do arquivo
if (!v_ok) {
  stop(sprintf(
    "TESTE 06 FALHOU: linhas=%s; descricao linha 2='%s'; linha 4='%s'",
    nrow(v_res), v_res$DESCRICAO[2], v_res$DESCRICAO[4]
  ), call. = FALSE)
}

# Confirma o sucesso
message("TESTE 06 OK: CP1252 lido com acentos corretos e numero de linha preservado")
invisible(TRUE)
