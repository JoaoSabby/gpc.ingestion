#' @title Preparação do teste integrado
#'
#' @description
#' Recomeça o teste integrado do zero: recria no Oracle de teste as tabelas de controle
#' e as tabelas de dados, limpa as pastas do processamento e grava os ZIPs de dois
#' meses consecutivos (`202609` e `202610`).
#'
#' @details
#' Executado dentro do contêiner `ludu` do `docker/compose.yaml`, a partir da pasta do
#' projeto:
#'
#' ```bash
#' docker compose exec ludu Rscript docker/teste/preparar_teste.R
#' ```
#'
#' 1. Confere a versão do Oracle: no Oracle 19, o DDL das tabelas de controle exige a
#'     Release Update 19.28 ou posterior, por causa das `ANNOTATIONS`.
#' 1. Remove as tabelas do schema `BDQ` deixadas por uma execução anterior.
#' 1. Executa, comando a comando, o `Sources/oracle_create_DI_LOAD_TABLES.sql` e o
#'     `docker/teste/oracle_create_TST_TABLES.sql`, como estão.
#' 1. Esvazia as pastas de entrada, de backup e dos stores mensais do `targets`, para que
#'     nenhum resultado guardado aponte para uma execução que não existe mais.
#' 1. Grava os ZIPs de cada mês, no padrão da entrada (`bdqv01_AAAAMM01.zip` e
#'     `bdqv02_AAAAMM01.zip`), com o TXT (`;` como separador, sem cabeçalho) e o layout
#'     de cada tabela.
#'
#' | ZIP | Tabela | Codificação | Casos cobertos |
#' | --- | --- | --- | --- |
#' | `bdqv01` | `tstv01` (`TST_CONTA`) | UTF-8 | data em formatos diferentes, número inválido, chave repetida, linha curta, CHECK de domínio, coluna extra no layout |
#' | `bdqv01` | `tstv03` (`TST_BORDA`) | UTF-8 | escala acima de 10, fração de segundo acima da precisão, ano 10000, texto acima do limite, `BINARY_FLOAT` fora da precisão |
#' | `bdqv02` | `tstv02` (`TST_CANAL`) | CP1252 | acentos e chaves já existentes no Oracle |
#'
#' Os arquivos intermediários dos ZIPs são gravados numa pasta temporária, removida ao
#' final. Todos os dados são fictícios.
#'
#' @references
#' RFC 4180: Common Format and MIME Type for CSV Files.
#' \url{https://www.rfc-editor.org/rfc/rfc4180}
#'
#' @md
#'
#' @author
#' {{< include /authors/authors.qmd >}}

# Funcoes de conexao do ambiente de teste e de execucao no Oracle, com os pacotes que usam
pacman::p_load(char = c("cli", "rlang", "stringr", "DBI", "duckdb"), install = FALSE)
invisible(lapply(
  c(
    file.path(Sys.getenv("R_DIR_GERAIS"), c("DuckdbConnection.R", "DuckdbGetQuery.R")),
    "gpc.gerais/Funcoes/DuckdbOracleExecute.R",
    "gpc.gerais/Funcoes/DuckdbOracleQuery.R"
  ),
  source
))

# Versao completa do Oracle de teste; no Oracle 19, o DDL exige a 19.28 (ANNOTATIONS)
oracleVersion <- numeric_version(DuckdbOracleQuery(
  "SELECT VERSION_FULL FROM PRODUCT_COMPONENT_VERSION WHERE ROWNUM = 1"
)$VERSION_FULL[1])
oracleMajor <- unlist(oracleVersion)[1]
message(sprintf("Oracle de teste na versao %s.", format(oracleVersion)))
if(oracleMajor == 19L && oracleVersion < "19.28"){
  stop("O DDL das tabelas de controle usa ANNOTATIONS, que exige o Oracle 19.28 ou posterior.",
    call. = FALSE)
}

# Remove as tabelas do BDQ deixadas por uma execucao anterior
DuckdbOracleExecute(paste(
  "BEGIN",
  "  FOR v_data_table IN (SELECT TABLE_NAME FROM USER_TABLES) LOOP",
  "    EXECUTE IMMEDIATE 'ALTER TABLE ' || v_data_table.TABLE_NAME || ' READ WRITE';",
  "    EXECUTE IMMEDIATE 'DROP TABLE ' || v_data_table.TABLE_NAME || ' CASCADE CONSTRAINTS PURGE';",
  "  END LOOP;",
  "END;",
  sep = "\n"
))

# Comandos dos scripts de DDL: sem o cabecalho, sem comentarios de linha e sem o ';' final
sqlCommands <- unlist(lapply(
  c("Sources/oracle_create_DI_LOAD_TABLES.sql", "docker/teste/oracle_create_TST_TABLES.sql"),
  function(pathScript){
    scriptText <- paste(readLines(pathScript, encoding = "UTF-8"), collapse = "\n")
    scriptText <- sub("(?s)^\\s*/\\*.*?\\*/", "", scriptText, perl = TRUE)
    scriptText <- gsub("(?m)^\\s*--.*$", "", scriptText, perl = TRUE)
    scriptCommands <- trimws(strsplit(scriptText, ";\\s*(\n|$)", perl = TRUE)[[1]])
    scriptCommands[nzchar(scriptCommands)]
  }
))

# Executa os comandos na ordem dos scripts
invisible(lapply(sqlCommands, DuckdbOracleExecute))
message(sprintf("Oracle de teste preparado: %d comandos executados.", length(sqlCommands)))

# Esvazia a entrada, o backup e os stores mensais
pathInput <- "/soft/bdq/data/Entrada/extratoresantigos"
unlink(
  c(
    list.files(pathInput, full.names = TRUE),
    list.files("/soft/bdq/backup/csv", full.names = TRUE),
    list.files("/soft/bdq/data/ufrgs/gpc.ingestion", full.names = TRUE)
  ),
  recursive = TRUE
)
dir.create(pathInput, recursive = TRUE, showWarnings = FALSE)

# Layouts das tabelas: a TST_CONTA traz uma coluna que nao existe no Oracle
layoutConta <- c("CAMPO;TIPO", "SEQUENCIA_CLIENTE;N", "COD_SITUACAO;C", "VALOR;N",
  "DATA_ABERTURA;D", "OBS_EXTRA;C")
layoutCanal <- c("CAMPO", "COD_CANAL", "DESC_CANAL")
layoutBorda <- c("CAMPO", "CHAVE_BF", "VALOR_N", "INSTANTE", "DATA_D", "TEXTO", "TEXTO2")

# Linhas de cada tabela por mes
dataMonths <- list(
  "202609" = list(
    conta = c("1;A;10,50;2025-01-15;x", "2;E;20;15/02/2025;y", "3;X;30;;z",
      "4;A;abc;2025-03-01;w", "5;A;5;2025-01-01;ok", "6;A", "7;AA;1;20250101;v",
      "8;E;1234567890123;;q"),
    canal = c("1;Agência", "2;Internet", "3;Caixa eletrônico"),
    borda = c("1;1.5;2026-01-01 10:00:00.123;2026-01-01;abcd;ok",
      "2;1.12345678901;;;;", "3;2;2026-01-01 10:00:00.1234;;;",
      "4;2;2026-01-01 10:00:00.123456789;;;", "5;2;;10000-01-01;;", "6;2;;;ééééé;",
      "7;2;;;;éééééééé", "16777216;3;;;;", "9;infinity;;;;",
      "10;2;;2026-01-01 10:00:00.5;;", "11;123456789012345678.1234567891;;;;")
  ),
  "202610" = list(
    conta = c("abc;A;11;2025-01-15;x", "2;Z;21;;y"),
    canal = c("1;Agência", "2;Internet", "3;Caixa eletrônico", "4;Correspondente"),
    borda = c("1;1.5;2026-01-01 10:00:00.123;2026-01-01;abcd;ok",
      "2;1.12345678901;;;;", "3;2;2026-01-01 10:00:00.1234;;;",
      "4;2;2026-01-01 10:00:00.123456789;;;", "5;2;;10000-01-01;;", "6;2;;;ééééé;",
      "7;2;;;;éééééééé", "16777216;3;;;;", "9;infinity;;;;",
      "10;2;;2026-01-01 10:00:00.5;;", "11;123456789012345678.1234567891;;;;", "12;7;;;;")
  )
)

# Pasta temporaria dos arquivos intermediarios dos ZIPs
pathWork <- tempfile("zips_teste_")
dir.create(pathWork)

# Grava os arquivos e os dois ZIPs de cada mes; a pasta temporaria e removida ao final
tryCatch(
  invisible(lapply(names(dataMonths), function(monthCode){
    monthLines <- dataMonths[[monthCode]]
    pathMonth <- file.path(pathWork, monthCode)
    dir.create(pathMonth)
    writeLines(monthLines$conta, file.path(pathMonth, "tstv01.txt"))
    writeLines(layoutConta, file.path(pathMonth, "tstv01_layout.csv"))
    writeLines(monthLines$borda, file.path(pathMonth, "tstv03.txt"))
    writeLines(layoutBorda, file.path(pathMonth, "tstv03_layout.csv"))
    writeLines(iconv(monthLines$canal, "UTF-8", "CP1252"), file.path(pathMonth, "tstv02.txt"),
      useBytes = TRUE)
    writeLines(layoutCanal, file.path(pathMonth, "tstv02_layout.csv"))
    zip::zipr(
      file.path(pathInput, sprintf("bdqv01_%s01.zip", monthCode)),
      file.path(pathMonth, c("tstv01.txt", "tstv01_layout.csv", "tstv03.txt", "tstv03_layout.csv"))
    )
    zip::zipr(
      file.path(pathInput, sprintf("bdqv02_%s01.zip", monthCode)),
      file.path(pathMonth, c("tstv02.txt", "tstv02_layout.csv"))
    )
  })),
  finally = unlink(pathWork, recursive = TRUE)
)
message("ZIPs do teste gravados em ", pathInput, ".")
