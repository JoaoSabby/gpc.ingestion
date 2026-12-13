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
#' 1. Remove as tabelas do schema `BDQ` deixadas por uma execução anterior.
#' 1. Executa, comando a comando, os scripts de DDL de `Sources/` e o
#'     `docker/teste/oracle_create_TST_TABLES.sql`, como estão.
#' 1. Esvazia as pastas de entrada, de backup e dos stores do `targets`.
#' 1. Grava os ZIPs de cada mês, no padrão da entrada (`bdqv01_AAAAMM01.zip` e
#'     `bdqv02_AAAAMM01.zip`), com o TXT (`<tabela>_AAAAMM01.txt`) em UTF-8 (`;` como separador, sem cabeçalho) e o
#'     layout de cada tabela.
#'
#' | ZIP | Tabela | Casos cobertos |
#' | --- | --- | --- |
#' | `bdqv01` | `tstv01` (`TST_CONTA`) | data em formatos diferentes, número inválido, linha curta, CHECK de domínio; em `202610`, coluna nova no layout, que reprova a carga |
#' | `bdqv01` | `tstv03` (`TST_BORDA`) | escala acima de 10, fração de segundo acima de seis dígitos, ano 10000, texto acima do limite |
#' | `bdqv02` | `tstv02` (`TST_CANAL`) | acentos e chaves já existentes no Oracle |
#' | `bdqv02` | `tstv04` (`TST_MOVIMENTO`) | mil linhas ou mais por mês, vírgula decimal, mês errado, CHECK, escala acima da declarada, timestamp impossível |
#'
#' Todos os dados são fictícios.
#'
#' @md
#'
#' @author
#' {{< include /authors/authors.qmd >}}

# Funcoes de conexao do ambiente de teste e de execucao no Oracle, com os pacotes que usam
pacman::p_load(char = c("cli", "rlang", "stringr", "purrr", "zip", "DBI", "duckdb"), install = FALSE)
walk(
  .x = c(
    file.path(
      Sys.getenv("R_DIR_GERAIS"),
      c("DuckdbConnection.R", "DuckdbGetQuery.R", "TemplateRead.R", "TemplateRender.R")
    ),
    "gpc.gerais/Funcoes/DuckdbGetQueryTemplate.R",
    "gpc.gerais/Funcoes/DuckdbOracleExecute.R",
    "gpc.gerais/Funcoes/DuckdbOracleQuery.R",
    "docker/teste/WriteTestZip.R"
  ),
  .f = source
)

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

# Scripts de DDL na ordem das dependencias entre as tabelas
ddlScripts <- c(
  "Sources/oracle_create_DI_INGEST_RUN.sql",
  "Sources/oracle_create_DI_INGEST_MAPPING.sql",
  "Sources/oracle_create_DI_INGEST_MANIFEST.sql",
  "Sources/oracle_create_DI_INGEST_AUDIT.sql",
  "Sources/oracle_create_DQ_PROFILE_COLUMN.sql",
  "docker/teste/oracle_create_TST_TABLES.sql"
)

# Comandos dos scripts: sem o cabecalho, sem comentarios de linha e sem o ';' final
sqlCommands <- map(
  .x = ddlScripts,
  .f = function(pathScript){
    scriptText <- str_flatten(readLines(pathScript, encoding = "UTF-8"), collapse = "\n")
    scriptText <- str_remove(scriptText, regex("^\\s*/\\*.*?\\*/", dotall = TRUE))
    scriptText <- str_remove_all(scriptText, regex("^\\s*--.*$", multiline = TRUE))
    scriptCommands <- str_trim(str_split_1(scriptText, ";\\s*(\n|$)"))
    scriptCommands[nzchar(scriptCommands)]
  }
) |>
  unlist()

# Executa os comandos na ordem dos scripts
walk(.x = sqlCommands, .f = DuckdbOracleExecute)
message("Oracle de teste preparado: ", length(sqlCommands), " comandos executados.")

# Esvazia a entrada, o backup e os stores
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

# Layouts das tabelas; em 202610 a TST_CONTA traz uma coluna que nao existe no Oracle
layoutConta <- c("CAMPO;TIPO", "SEQUENCIA_CLIENTE;N", "COD_SITUACAO;C", "VALOR;N",
  "DATA_ABERTURA;D")
layoutCanal <- c("CAMPO", "COD_CANAL", "DESC_CANAL")
layoutBorda <- c("CAMPO", "CHAVE", "VALOR_N", "INSTANTE", "DATA_D", "TEXTO", "TEXTO2")

# Linhas da TST_BORDA, iguais nos dois meses; 202610 tem uma linha a mais
bordaLines <- c("1;1.5;2026-01-01 10:00:00.123;2026-01-01;abcd;ok",
  "2;1.12345678901;;;;", "3;2;2026-01-01 10:00:00.1234;;;",
  "4;2;2026-01-01 10:00:00.123456789;;;", "5;2;;10000-01-01;;", "6;2;;;ééééé;",
  "7;2;;;;éééééééé", "16777216;3;;;;", "9;infinity;;;;",
  "10;2;;2026-01-01 10:00:00.5;;", "11;123456789012345678.1234567891;;;;")

# Linhas sinteticas da TST_MOVIMENTO: virgula decimal nas linhas pares e quatro linhas
# invalidas no fim (mes errado, CHECK, escala acima de 4 casas e timestamp impossivel)
ComposeMovimentoLines <- function(dataReferencia, rowCount){
  movimentoIds <- seq_len(rowCount)
  movimentoTaxas <- as.character(round(movimentoIds / 7, 4L))
  isEven <- (movimentoIds %% 2L == 0L)
  movimentoTaxas[isEven] <- chartr(".", ",", movimentoTaxas[isEven])
  movimentoLines <- paste(
    dataReferencia,
    movimentoIds,
    paste0(
      str_sub(dataReferencia, 1L, 8L), str_pad(movimentoIds %% 28L + 1L, 2L, pad = "0"), " ",
      str_pad(movimentoIds %% 24L, 2L, pad = "0"), ":15:30.", str_pad(movimentoIds, 6L, pad = "0")
    ),
    movimentoIds * 1.5 + 0.000001,
    movimentoTaxas,
    movimentoIds * 1e-3,
    c("C", "D")[movimentoIds %% 2L + 1L],
    paste("Lançamento nº", movimentoIds),
    paste0(str_pad(movimentoIds %% 28L + 1L, 2L, pad = "0"), "/01/2026"),
    sep = ";"
  )
  c(
    movimentoLines,
    paste0("2025-01-01;", rowCount + 1L, ";;1;1;1;C;mes errado;"),
    paste0(dataReferencia, ";", rowCount + 2L, ";;1;1;1;X;tipo fora do dominio;"),
    paste0(dataReferencia, ";", rowCount + 3L, ";;1;1,12345;1;D;escala;"),
    paste0(dataReferencia, ";", rowCount + 4L, ";2026-13-01 00:00:00;1;1;1;C;instante;")
  )
}
layoutMovimento <- c("CAMPO", "DATA_REFERENCIA", "ID_MOVIMENTO", "INSTANTE", "VALOR", "TAXA",
  "MEDIDA", "TIPO", "DESCRICAO", "DATA_LANCAMENTO")

# ZIPs de 202609
WriteTestZip(
  zipPath  = file.path(pathInput, "bdqv01_20260901.zip"),
  zipFiles = list(
    tstv01_20260901.txt = c("1;A;10,50;2025-01-15", "2;E;20;15/02/2025", "3;X;30;",
      "4;A;abc;2025-03-01", "5;A;5;2025-01-01", "6;A", "7;AA;1;20250101",
      "8;E;1234567890123;"),
    tstv01_20260901_layout.txt = layoutConta,
    tstv03_20260901.txt = bordaLines,
    tstv03_20260901_layout.txt = layoutBorda
  )
)
WriteTestZip(
  zipPath  = file.path(pathInput, "bdqv02_20260901.zip"),
  zipFiles = list(
    tstv02_20260901.txt = c("1;Agência", "2;Internet", "3;Caixa eletrônico"),
    tstv02_20260901_layout.txt = layoutCanal,
    tstv04_20260901.txt = ComposeMovimentoLines("2026-09-01", 1000L),
    tstv04_20260901_layout.txt = layoutMovimento
  )
)

# ZIPs de 202610; a TST_CONTA traz a coluna nova OBS_EXTRA
WriteTestZip(
  zipPath  = file.path(pathInput, "bdqv01_20261001.zip"),
  zipFiles = list(
    tstv01_20261001.txt = c("abc;A;11;2025-01-15;x", "2;Z;21;;y", "3;A;5;2025-01-01;z"),
    tstv01_20261001_layout.txt = c(layoutConta, "OBS_EXTRA;C"),
    tstv03_20261001.txt = c(bordaLines, "12;7;;;;"),
    tstv03_20261001_layout.txt = layoutBorda
  )
)
WriteTestZip(
  zipPath  = file.path(pathInput, "bdqv02_20261001.zip"),
  zipFiles = list(
    tstv02_20261001.txt = c("1;Agência", "2;Internet", "3;Caixa eletrônico",
      "4;Correspondente"),
    tstv02_20261001_layout.txt = layoutCanal,
    tstv04_20261001.txt = ComposeMovimentoLines("2026-10-01", 1200L),
    tstv04_20261001_layout.txt = layoutMovimento
  )
)

# ZIPs de 202611, todos validos
WriteTestZip(
  zipPath  = file.path(pathInput, "bdqv01_20261101.zip"),
  zipFiles = list(
    tstv01_20261101.txt = c("1;A;12;2025-01-15", "2;E;22;", "3;A;6;2025-01-01", "4;E;7,25;"),
    tstv01_20261101_layout.txt = layoutConta,
    tstv03_20261101.txt = c(bordaLines, "12;7;;;;", "13;8;;;;"),
    tstv03_20261101_layout.txt = layoutBorda
  )
)
WriteTestZip(
  zipPath  = file.path(pathInput, "bdqv02_20261101.zip"),
  zipFiles = list(
    tstv02_20261101.txt = c("1;Agência", "2;Internet", "3;Caixa eletrônico",
      "4;Correspondente", "5;Aplicativo"),
    tstv02_20261101_layout.txt = layoutCanal,
    tstv04_20261101.txt = ComposeMovimentoLines("2026-11-01", 1500L),
    tstv04_20261101_layout.txt = layoutMovimento
  )
)
message("ZIPs do teste gravados em ", pathInput, ".")
