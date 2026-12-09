#' @title Teste 04: leitura Oracle pela extensao oracle com oracle_query()
#' @usage Rscript SandBox/04_ora_leitura_nativa.R
#' @description Confirma que a extensao oracle executa SQL nativo do Oracle e devolve o resultado ao DuckDB, pela funcao oracle_query().
#' @details
#' Este teste cobre apenas a leitura nativa. A execucao de DDL e de PL/SQL (DBMS_STATS, CREATE TABLE) depende de uma funcao da extensao que ainda nao foi confirmada, e fica fora deste script (ver testes.md).
#'
#' Fluxo logico:
#' 1. Executa SELECT de uma linha no dual, pela extensao oracle.
#' 2. Confere o valor devolvido.
#'
#' Funcoes chamadas:
#' - DuckdbOracleQuery() (gpc.gerais/Funcoes do projeto), que usa oracle_query()
#' - DuckdbGetQuery() (gpc.gerais/Funcoes)
#' - DuckdbConnection() (gpc.gerais/Funcoes), chamada internamente por DuckdbGetQuery()
#' @returns invisible(TRUE) quando o teste passa; erro quando falha.
#' @seealso 05_oraduck_copy.R
#' @references plano_producao.md, secao 13, item 2 (parte de leitura)

# Pasta das funcoes reutilizaveis (gpc.gerais); pode ser trocada por variavel de ambiente
v_dir_gerais <- Sys.getenv("R_DIR_GERAIS", "/soft/bdq/link/ufrgs/gpc.gerais/Funcoes")

# Carrega as funcoes de consulta usadas pelo teste
source(file.path(v_dir_gerais, "DuckdbConnection.R"))
source(file.path(v_dir_gerais, "DuckdbGetQuery.R"))
source("gpc.gerais/Funcoes/DuckdbOracleQuery.R")

# Consulta nativa do Oracle pela extensao oracle (oracle_query), pela funcao do projeto
v_res <- DuckdbOracleQuery("SELECT 42 AS N FROM dual")

# Confere uma linha com o valor 42
v_ok <- nrow(v_res) == 1L && identical(as.numeric(v_res$N[1]), 42)

# Encerra com erro se o valor nao bateu
if(!v_ok) stop("TESTE 04 FALHOU: oracle_query() nao devolveu o valor esperado", call. = FALSE)

# Confirma o sucesso
message("TESTE 04 OK: oracle_query() executou SQL nativo no Oracle e devolveu o resultado")
invisible(TRUE)
