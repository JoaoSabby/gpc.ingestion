#' @title Teste 01: gravacao de BLOB em ora.BDQ pela extensao oracle
#' @usage Rscript SandBox/01_oracle_blob.R
#' @description Confirma que a extensao oracle grava um BLOB, a partir de uma tabela do qk, em uma tabela do schema BDQ do Oracle de teste.
#' @details
#' Pre-requisito: tabela BDQ.TST_BLOB_DESTINO criada no Oracle de teste (ver testes.md).
#'
#' Fluxo logico:
#' 1. Gera 1000 bytes de teste e os converte em hexadecimal.
#' 2. Grava a origem em uma tabela do qk, com from_hex().
#' 3. Insere a origem em ora.BDQ.TST_BLOB_DESTINO pela extensao oracle.
#' 4. Le o BLOB de volta em hexadecimal e compara com o original.
#' 5. Remove os dados de teste do Oracle e do qk.
#'
#' Funcoes chamadas:
#' - DuckdbExecute() (gpc.gerais/Funcoes)
#' - DuckdbGetQuery() (gpc.gerais/Funcoes)
#' - DuckdbOracleExecute() (gpc.gerais/Funcoes do projeto), na limpeza do destino
#' - DuckdbConnection() (gpc.gerais/Funcoes), chamada internamente por DuckdbExecute() e DuckdbGetQuery()
#' @returns invisible(TRUE) quando o teste passa; erro quando falha.
#' @seealso 02_zipfs_store_rejects.R, 03_autometric_on_exit.R
#' @references plano_producao.md, secao 13, item 1

# Pasta das funcoes reutilizaveis (gpc.gerais); pode ser trocada por variavel de ambiente
v_dir_gerais <- Sys.getenv("R_DIR_GERAIS", "/soft/bdq/link/ufrgs/gpc.gerais/Funcoes")

# Carrega as funcoes de conexao e de execucao usadas pelo teste
source(file.path(v_dir_gerais, "DuckdbConnection.R"))
source(file.path(v_dir_gerais, "DuckdbExecute.R"))
source(file.path(v_dir_gerais, "DuckdbGetQuery.R"))

# Comandos nativos no Oracle, pela funcao do projeto
source("gpc.gerais/Funcoes/DuckdbOracleExecute.R")

# Identificador fixo do teste, usado para limpeza
v_id_teste <- "TESTE_BLOB_01"

# Gera 1000 bytes de teste e os converte em texto hexadecimal maiusculo
v_payload_raw <- charToRaw(strrep("BLOB", 250))
v_payload_hex <- toupper(paste(as.character(v_payload_raw), collapse = ""))

# Limpeza previa, caso uma execucao anterior tenha parado no meio
DuckdbOracleExecute(paste0("DELETE FROM BDQ.TST_BLOB_DESTINO WHERE ID_TESTE = '", v_id_teste, "'"))
DuckdbExecute("DROP TABLE IF EXISTS qk.main.TST_BLOB_ORIGEM")

# Cria a origem no qk; o hexadecimal vira BLOB com from_hex()
DuckdbExecute(paste0(
  "CREATE TABLE qk.main.TST_BLOB_ORIGEM AS ",
  "SELECT '", v_id_teste, "' AS ID_TESTE, from_hex('", v_payload_hex, "') AS PAYLOAD"
))

# Insere no Oracle pela extensao oracle
DuckdbExecute(paste0(
  "INSERT INTO ora.BDQ.TST_BLOB_DESTINO (ID_TESTE, PAYLOAD) ",
  "SELECT ID_TESTE, PAYLOAD FROM qk.main.TST_BLOB_ORIGEM"
))

# Le o BLOB de volta do Oracle e converte para hexadecimal
v_lido <- DuckdbGetQuery(paste0(
  "SELECT upper(hex(PAYLOAD)) AS HEX_PAYLOAD ",
  "FROM ora.BDQ.TST_BLOB_DESTINO WHERE ID_TESTE = '", v_id_teste, "'"
))

# Compara o conteudo lido com o original: uma linha e o mesmo hexadecimal
v_ok <- nrow(v_lido) == 1L && identical(v_lido$HEX_PAYLOAD[1], v_payload_hex)

# Limpeza dos dados de teste no Oracle e no qk
DuckdbOracleExecute(paste0("DELETE FROM BDQ.TST_BLOB_DESTINO WHERE ID_TESTE = '", v_id_teste, "'"))
DuckdbExecute("DROP TABLE IF EXISTS qk.main.TST_BLOB_ORIGEM")

# Encerra com erro se o conteudo nao bateu
if(!v_ok) stop("TESTE 01 FALHOU: BLOB lido do Oracle difere do original", call. = FALSE)

# Confirma o sucesso
message("TESTE 01 OK: BLOB gravado e lido pela extensao oracle")
invisible(TRUE)
