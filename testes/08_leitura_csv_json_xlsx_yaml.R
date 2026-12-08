#' @title Teste 08: leitura de CSV, JSON, XLSX e YAML
#' @usage Rscript testes/08_leitura_csv_json_xlsx_yaml.R
#' @description Confirma que os formatos de appendix sao lidos: CSV, JSON e XLSX pelas extensoes do DuckDB e YAML pelo pacote yaml do R.
#' @details
#' Fluxo logico:
#' 1. Grava um arquivo de cada formato em uma pasta temporaria, com 10 linhas e as mesmas colunas.
#' 2. Le CSV, JSON e XLSX pelo DuckDB e confere a contagem de linhas e a soma de uma coluna numerica.
#' 3. Le o YAML pelo pacote yaml e confere a contagem de registros.
#' 4. Remove a pasta temporaria.
#'
#' Funcoes chamadas:
#' - DuckdbExecute() e DuckdbGetQuery() (gpc.gerais/Funcoes)
#' - DuckdbConnection() (gpc.gerais/Funcoes), chamada internamente pelas duas funcoes
#' - yaml::write_yaml() e yaml::read_yaml()
#' @returns invisible(TRUE) quando o teste passa; erro quando falha.
#' @seealso 02_zipfs_store_rejects.R
#' @references plano_producao.md, secao 13, item 7

# Pasta das funcoes reutilizaveis (gpc.gerais); pode ser trocada por variavel de ambiente
v_dir_gerais <- Sys.getenv("R_DIR_GERAIS", "/soft/bdq/link/ufrgs/gpc.gerais/Funcoes")

# Carrega as funcoes de execucao e consulta usadas pelo teste
source(file.path(v_dir_gerais, "DuckdbConnection.R"))
source(file.path(v_dir_gerais, "DuckdbExecute.R"))
source(file.path(v_dir_gerais, "DuckdbGetQuery.R"))

# Carrega as extensoes de JSON e Excel, que o script de inicializacao da conexao nao carrega
DuckdbExecute("LOAD json")
DuckdbExecute("LOAD excel")

# Pasta temporaria e caminhos dos arquivos de teste
v_dir_teste <- tempfile("formatos_teste_")
dir.create(v_dir_teste)
v_csv <- gsub("\\\\", "/", file.path(v_dir_teste, "tst.csv"))
v_json <- gsub("\\\\", "/", file.path(v_dir_teste, "tst.json"))
v_xlsx <- gsub("\\\\", "/", file.path(v_dir_teste, "tst.xlsx"))
v_yaml <- file.path(v_dir_teste, "tst.yaml")

# Origem comum no dk: 10 linhas com ID e VALOR (1 a 10)
DuckdbExecute("CREATE OR REPLACE TABLE dk.main.TST_FORMATOS AS SELECT i AS ID, i AS VALOR FROM range(1, 11) t(i)")

# Grava a mesma origem em CSV, JSON e XLSX pelas extensoes do DuckDB
DuckdbExecute(sprintf("COPY dk.main.TST_FORMATOS TO '%s' (FORMAT CSV, HEADER TRUE, DELIMITER ';')", v_csv))
DuckdbExecute(sprintf("COPY dk.main.TST_FORMATOS TO '%s' (FORMAT JSON)", v_json))
DuckdbExecute(sprintf("COPY dk.main.TST_FORMATOS TO '%s' (FORMAT XLSX, HEADER TRUE)", v_xlsx))

# Grava o mesmo conteudo em YAML com o pacote yaml; uma lista de 10 registros
v_lista <- lapply(1:10, function(i) list(ID = i, VALOR = i))
yaml::write_yaml(v_lista, v_yaml)

# Le CSV, JSON e XLSX pelo DuckDB; confere contagem e soma de VALOR (1 a 10 = 55)
v_csv_res <- DuckdbGetQuery(sprintf("SELECT count(*) AS N, sum(VALOR) AS SOMA FROM read_csv('%s', delim = ';', header = true)", v_csv))
v_json_res <- DuckdbGetQuery(sprintf("SELECT count(*) AS N, sum(VALOR) AS SOMA FROM read_json('%s')", v_json))
v_xlsx_res <- DuckdbGetQuery(sprintf("SELECT count(*) AS N, sum(CAST(VALOR AS INTEGER)) AS SOMA FROM read_xlsx('%s')", v_xlsx))

# Le o YAML pelo pacote yaml e conta os registros
v_yaml_res <- yaml::read_yaml(v_yaml)
v_yaml_n <- length(v_yaml_res)
v_yaml_soma <- sum(vapply(v_yaml_res, function(r) as.numeric(r$VALOR), numeric(1)))

# Remove a pasta temporaria e a origem no dk
unlink(v_dir_teste, recursive = TRUE)
DuckdbExecute("DROP TABLE IF EXISTS dk.main.TST_FORMATOS")

# Criterios: 10 linhas e soma 55 em cada formato
v_ok_csv <- v_csv_res$N == 10 && v_csv_res$SOMA == 55
v_ok_json <- v_json_res$N == 10 && v_json_res$SOMA == 55
v_ok_xlsx <- v_xlsx_res$N == 10 && v_xlsx_res$SOMA == 55
v_ok_yaml <- v_yaml_n == 10 && v_yaml_soma == 55

# Encerra com erro indicando o formato que falhou
if (!v_ok_csv) stop(sprintf("TESTE 08 FALHOU: CSV N=%s SOMA=%s", v_csv_res$N, v_csv_res$SOMA), call. = FALSE)
if (!v_ok_json) stop(sprintf("TESTE 08 FALHOU: JSON N=%s SOMA=%s", v_json_res$N, v_json_res$SOMA), call. = FALSE)
if (!v_ok_xlsx) stop(sprintf("TESTE 08 FALHOU: XLSX N=%s SOMA=%s", v_xlsx_res$N, v_xlsx_res$SOMA), call. = FALSE)
if (!v_ok_yaml) stop(sprintf("TESTE 08 FALHOU: YAML N=%s SOMA=%s", v_yaml_n, v_yaml_soma), call. = FALSE)

# Confirma o sucesso
message("TESTE 08 OK: CSV, JSON, XLSX e YAML lidos com 10 registros e soma 55")
invisible(TRUE)
