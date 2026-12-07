#' @title Teste 07: funcao uuidv7() no DuckDB 2.0.1
#' @usage Rscript testes/07_uuidv7.R
#' @description Confirma que uuidv7() gera identificadores no formato UUIDv7 (RFC 9562), com 36 caracteres, versao 7 e sem repeticao.
#' @details
#' Fluxo logico:
#' 1. Gera 1000 identificadores com uuidv7() no DuckDB.
#' 2. Confere o tamanho de 36 caracteres.
#' 3. Confere a versao 7 na posicao 15 e as variantes 8, 9, a ou b na posicao 20.
#' 4. Confere que nao ha repeticao.
#'
#' Funcoes chamadas:
#' - DuckdbGetQuery() (gpc.gerais/Funcoes)
#' - DuckdbConnection() (gpc.gerais/Funcoes), chamada internamente por DuckdbGetQuery()
#' @returns invisible(TRUE) quando o teste passa; erro quando falha.
#' @seealso 06_cp1252_encodings.R
#' @references plano_producao.md, secao 13, item 6; RFC 9562

# Pasta das funcoes reutilizaveis (gpc.gerais); pode ser trocada por variavel de ambiente
v_dir_gerais <- Sys.getenv("R_DIR_GERAIS", "/soft/bdq/link/ufrgs/gpc.gerais/Funcoes")

# Carrega a funcao de consulta usada pelo teste
source(file.path(v_dir_gerais, "DuckdbConnection.R"))
source(file.path(v_dir_gerais, "DuckdbGetQuery.R"))

# Gera 1000 identificadores pelo DuckDB
v_res <- DuckdbGetQuery(sql = "SELECT CAST(uuidv7() AS VARCHAR) AS ID FROM range(1000)")

# Criterio 1: todos com 36 caracteres
v_tamanho <- all(nchar(v_res$ID) == 36L)

# Criterio 2: versao 7 na posicao 15 (caractere 14 em base 0) e variante RFC na posicao 20
v_versao <- all(substr(v_res$ID, 15, 15) == "7")
v_variante <- all(grepl("^[89ab]$", substr(v_res$ID, 20, 20), ignore.case = TRUE))

# Criterio 3: nenhum identificador repetido
v_unicos <- !anyDuplicated(v_res$ID)

# Encerra com erro indicando o criterio que falhou
if (!v_tamanho) stop("TESTE 07 FALHOU: uuidv7() nao gerou 36 caracteres", call. = FALSE)
if (!v_versao) stop("TESTE 07 FALHOU: versao 7 ausente na posicao 15", call. = FALSE)
if (!v_variante) stop("TESTE 07 FALHOU: variante RFC ausente na posicao 20", call. = FALSE)
if (!v_unicos) stop("TESTE 07 FALHOU: identificadores repetidos", call. = FALSE)

# Confirma o sucesso
message("TESTE 07 OK: uuidv7() gerou 1000 identificadores unicos no formato RFC 9562")
invisible(TRUE)
