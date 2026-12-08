#' @title Teste 02: leitura de TXT dentro de ZIP com zipfs e store_rejects
#' @usage Rscript testes/02_zipfs_store_rejects.R
#' @description Confirma que o DuckDB le um TXT de dentro de um ZIP pela extensao zipfs e separa as linhas com erro usando store_rejects.
#' @details
#' Fluxo logico:
#' 1. Cria um TXT de teste com 10 linhas validas e 3 linhas com erro de numero de campos.
#' 2. Compacta o TXT em um ZIP temporario com o pacote zip.
#' 3. Le o TXT dentro do ZIP com read_csv() e ignore_errors/store_rejects.
#' 4. Confere a contagem de linhas validas (10) e de linhas rejeitadas (3).
#' 5. Remove a pasta temporaria.
#'
#' Funcoes chamadas:
#' - DuckdbGetQuery() (gpc.gerais/Funcoes)
#' - DuckdbConnection() (gpc.gerais/Funcoes), chamada internamente por DuckdbGetQuery()
#'
#' Observacao: a contagem de rejeitadas e uma segunda consulta, porque a tabela reject_errors so existe depois da leitura com store_rejects, na mesma sessao do DuckDB.
#' @returns invisible(TRUE) quando o teste passa; erro quando falha.
#' @seealso 01_oracle_blob.R, 03_autometric_on_exit.R
#' @references plano_producao.md, secao 13, item 4

# Pasta das funcoes reutilizaveis (gpc.gerais); pode ser trocada por variavel de ambiente
v_dir_gerais <- Sys.getenv("R_DIR_GERAIS", "/soft/bdq/link/ufrgs/gpc.gerais/Funcoes")

# Carrega as funcoes de consulta usadas pelo teste
source(file.path(v_dir_gerais, "DuckdbConnection.R"))
source(file.path(v_dir_gerais, "DuckdbGetQuery.R"))

# Carrega a extensao zipfs, que o script de inicializacao da conexao nao carrega
DuckdbGetQuery("LOAD zipfs")

# Pasta temporaria do teste
v_dir_teste <- tempfile("zipfs_teste_")
dir.create(v_dir_teste)

# Caminho do TXT de teste dentro da pasta temporaria
v_txt <- file.path(v_dir_teste, "tstv01.txt")

# 10 linhas validas com 3 campos e 3 linhas com numero errado de campos
v_linhas_validas <- sprintf("%02d;VALOR_%02d;OK", 1:10, 1:10)
v_linhas_erro <- c("11;VALOR_11", "12;VALOR_12", "13;VALOR_13;OK;EXTRA")
writeLines(c(v_linhas_validas, v_linhas_erro), v_txt)

# Compacta o TXT em um ZIP; o nome interno fica tstv01.txt
v_zip <- file.path(v_dir_teste, "bdqv01_TESTE.zip")
zip::zipr(zipfile = v_zip, files = v_txt, root = v_dir_teste)

# Caminho do arquivo dentro do ZIP na sintaxe da extensao zipfs, com barras normais
v_fonte <- sprintf("zip://%s/tstv01.txt", gsub("\\\\", "/", v_zip))

# Le o TXT de dentro do ZIP e conta as linhas validas; a leitura cria a tabela reject_errors
v_contagem <- DuckdbGetQuery(sprintf(paste0(
  "SELECT count(*) AS VALIDAS FROM read_csv('%s', delim = ';', header = false, ",
  "columns = {'C1': 'VARCHAR', 'C2': 'VARCHAR', 'C3': 'VARCHAR'}, ",
  "ignore_errors = true, store_rejects = true)"
), v_fonte))

# Conta as linhas rejeitadas pela leitura anterior; a tabela so existe depois dela
v_contagem$REJEITADAS <- DuckdbGetQuery("SELECT count(*) AS N FROM reject_errors")$N

# Valores esperados do teste
v_validas_esperadas <- 10L
v_rejeitadas_esperadas <- 3L

# Confere as duas contagens com o esperado
v_ok <- v_contagem$VALIDAS == v_validas_esperadas && v_contagem$REJEITADAS == v_rejeitadas_esperadas

# Remove a pasta temporaria com o ZIP e o TXT
unlink(v_dir_teste, recursive = TRUE)

# Encerra com erro se alguma contagem nao bateu
if (!v_ok) {
  stop(sprintf(
    "TESTE 02 FALHOU: validas=%s (esperado %s), rejeitadas=%s (esperado %s)",
    v_contagem$VALIDAS, v_validas_esperadas, v_contagem$REJEITADAS, v_rejeitadas_esperadas
  ), call. = FALSE)
}

# Confirma o sucesso
message("TESTE 02 OK: zipfs leu o TXT dentro do ZIP e store_rejects separou as 3 linhas com erro")
invisible(TRUE)
