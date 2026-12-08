#' @title Teste 05: carga em lote com oraduck (COPY FORMAT ORADUCK)
#' @usage Rscript testes/05_oraduck_copy.R
#' @description Confirma que o COPY com FORMAT ORADUCK grava uma tabela do dk em uma tabela do Oracle de teste, sem indice, com os tipos mapeados corretamente.
#' @details
#' Pre-requisito: tabela BDQ.TST_COPY_DESTINO criada no Oracle de teste (ver testes.md).
#'
#' Fluxo logico:
#' 1. Cria em dk.main uma origem com 100 linhas: ID inteiro, NOME texto, DATA_REFERENCIA data e VALOR decimal.
#' 2. Grava a origem no Oracle com COPY ... (FORMAT ORADUCK).
#' 3. Compara a contagem e a soma de VALOR entre a origem e o destino.
#' 4. Compara a data mais antiga, que confere o mapeamento de DATE.
#' 5. Remove os dados de teste do Oracle e do dk.
#'
#' Funcoes chamadas:
#' - DuckdbExecute() e DuckdbGetQuery() (gpc.gerais/Funcoes)
#' - DuckdbOracleExecute() (gpc.gerais/Funcoes do projeto), na limpeza do destino
#' - DuckdbConnection() (gpc.gerais/Funcoes), chamada internamente pelas duas funcoes
#' @returns invisible(TRUE) quando o teste passa; erro quando falha.
#' @seealso 04_ora_leitura_nativa.R, 06_cp1252_encodings.R
#' @references plano_producao.md, secao 13, item 3

# Pasta das funcoes reutilizaveis (gpc.gerais); pode ser trocada por variavel de ambiente
v_dir_gerais <- Sys.getenv("R_DIR_GERAIS", "/soft/bdq/link/ufrgs/gpc.gerais/Funcoes")

# Carrega as funcoes de conexao, execucao e consulta usadas pelo teste
source(file.path(v_dir_gerais, "DuckdbConnection.R"))
source(file.path(v_dir_gerais, "DuckdbExecute.R"))
source(file.path(v_dir_gerais, "DuckdbGetQuery.R"))

# Comandos nativos no Oracle, pela funcao do projeto
source("gpc.gerais/Funcoes/DuckdbOracleExecute.R")

# Limpeza previa do destino e da origem, caso uma execucao anterior tenha parado no meio
DuckdbOracleExecute("DELETE FROM BDQ.TST_COPY_DESTINO")
DuckdbExecute("DROP TABLE IF EXISTS dk.main.TST_COPY_ORIGEM")

# Cria a origem no dk com 100 linhas de teste
DuckdbExecute(paste0(
  "CREATE TABLE dk.main.TST_COPY_ORIGEM AS ",
  "SELECT i AS ID, 'NOME_' || i AS NOME, ",
  "DATE '2026-09-01' + CAST(i AS INTEGER) AS DATA_REFERENCIA, ",
  "CAST(i AS DECIMAL(12,2)) / 4 AS VALOR ",
  "FROM range(1, 101) t(i)"
))

# Carga em lote no Oracle pelo oraduck, sem indice no destino
DuckdbExecute(paste0(
  "COPY dk.main.TST_COPY_ORIGEM TO 'BDQ.TST_COPY_DESTINO' (FORMAT ORADUCK, CONNECTION 'ora_bulk')"
))

# Consulta a origem e o destino na mesma forma, para comparar contagem, soma e data minima;
# o DATE do Oracle chega como TIMESTAMP e e convertido para DATE antes da comparacao
v_origem <- DuckdbGetQuery(paste0(
  "SELECT count(*) AS N, sum(VALOR) AS SOMA, CAST(min(DATA_REFERENCIA) AS DATE) AS DATA_MIN ",
  "FROM dk.main.TST_COPY_ORIGEM"
))
v_destino <- DuckdbGetQuery(paste0(
  "SELECT count(*) AS N, sum(VALOR) AS SOMA, CAST(min(DATA_REFERENCIA) AS DATE) AS DATA_MIN ",
  "FROM ora.BDQ.TST_COPY_DESTINO"
))

# Confere contagem, soma e data minima; a soma e comparada com tolerancia para decimal
v_ok <- v_origem$N == v_destino$N &&
  abs(as.numeric(v_origem$SOMA) - as.numeric(v_destino$SOMA)) < 0.005 &&
  as.character(v_origem$DATA_MIN) == as.character(v_destino$DATA_MIN)

# Limpeza dos dados de teste no Oracle e no dk
DuckdbOracleExecute("DELETE FROM BDQ.TST_COPY_DESTINO")
DuckdbExecute("DROP TABLE IF EXISTS dk.main.TST_COPY_ORIGEM")

# Encerra com erro indicando os valores lidos
if (!v_ok) {
  stop(sprintf(
    "TESTE 05 FALHOU: origem N=%s SOMA=%s DATA_MIN=%s; destino N=%s SOMA=%s DATA_MIN=%s",
    v_origem$N, v_origem$SOMA, v_origem$DATA_MIN,
    v_destino$N, v_destino$SOMA, v_destino$DATA_MIN
  ), call. = FALSE)
}

# Confirma o sucesso
message("TESTE 05 OK: COPY FORMAT ORADUCK gravou 100 linhas com contagem, soma e data conferidas")
invisible(TRUE)
