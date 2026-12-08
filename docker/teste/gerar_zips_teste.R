#' @title Geração dos ZIPs do teste integrado
#'
#' @description
#' Grava na pasta de entrada do contêiner de processamento os ZIPs de dois meses
#' consecutivos (`202609` e `202610`) para as três tabelas do teste integrado, com
#' linhas válidas e linhas que devem ser rejeitadas.
#'
#' @details
#' Executado dentro do contêiner `ludu` do `docker/compose.yaml`, a partir da pasta do
#' projeto:
#'
#' ```bash
#' docker compose exec ludu Rscript docker/teste/gerar_zips_teste.R
#' ```
#'
#' Cada mês tem dois ZIPs, no padrão da entrada (`bdqv01_AAAAMM01.zip` e
#' `bdqv02_AAAAMM01.zip`), com o TXT (`;` como separador, sem cabeçalho) e o layout de
#' cada tabela:
#'
#' | ZIP | Tabela | Codificação | Casos cobertos |
#' | --- | --- | --- | --- |
#' | `bdqv01` | `tstv01` (`TST_CONTA`) | UTF-8 | data em formatos diferentes, número inválido, chave repetida, linha curta, CHECK de domínio, coluna extra no layout |
#' | `bdqv01` | `tstv03` (`TST_BORDA`) | UTF-8 | escala acima de 10, fração de segundo acima da precisão, ano 10000, texto acima do limite, `BINARY_FLOAT` fora da precisão |
#' | `bdqv02` | `tstv02` (`TST_CANAL`) | CP1252 | acentos e chaves já existentes no Oracle |
#'
#' Os ZIPs anteriores da pasta de entrada são substituídos. Os arquivos intermediários
#' são gravados numa pasta temporária, removida ao final. Todos os dados são fictícios.
#'
#' @references
#' RFC 4180: Common Format and MIME Type for CSV Files.
#' \url{https://www.rfc-editor.org/rfc/rfc4180}
#'
#' @md
#'
#' @author
#' {{< include /docs/authors.qmd >}}

# Pasta de entrada do servidor e pasta temporaria dos arquivos intermediarios
pathInput <- "/soft/bdq/data/Entrada/extratoresantigos"
pathWork <- tempfile("zips_teste_")
dir.create(pathInput, recursive = TRUE, showWarnings = FALSE)
dir.create(pathWork)
on.exit(unlink(pathWork, recursive = TRUE), add = TRUE)

# Layouts das tabelas: a TST_CONTA traz uma coluna que nao existe no Oracle
layoutConta <- c("CAMPO;TIPO", "SEQUENCIA_CLIENTE;N", "COD_SITUACAO;C", "VALOR;N",
  "DATA_ABERTURA;D", "OBS_EXTRA;C")
layoutCanal <- c("CAMPO", "COD_CANAL", "DESC_CANAL")
layoutBorda <- c("CAMPO", "CHAVE_BF", "VALOR_N", "INSTANTE", "DATA_D", "TEXTO", "TEXTO2")

# Linhas de cada tabela por mes
dataMonths <- list(
  "202609" = list(
    conta = c("1;A;10,50;2025-01-15;x", "2;E;20;15/02/2025;y", "3;X;30;;z",
      "4;A;abc;2025-03-01;w", "2;A;5;2025-01-01;dup", "6;A", "7;AA;1;20250101;v",
      "8;E;1234567890123;;q"),
    canal = c("1;Agência", "2;Internet", "3;Caixa eletrônico"),
    borda = c("1;1.5;2026-01-01 10:00:00.123;2026-01-01;abcd;ok",
      "2;1.12345678901;;;;", "3;2;2026-01-01 10:00:00.1234;;;",
      "4;2;2026-01-01 10:00:00.123456789;;;", "5;2;;10000-01-01;;", "6;2;;;ééééé;",
      "7;2;;;;éééééééé", "16777216;3;;;;", "16777217;4;;;;", "9;infinity;;;;",
      "10;2;;2026-01-01 10:00:00.5;;", "11;123456789012345678.1234567891;;;;")
  ),
  "202610" = list(
    conta = c("abc;A;11;2025-01-15;x", "2;Z;21;;y"),
    canal = c("1;Agência", "2;Internet", "3;Caixa eletrônico", "4;Correspondente"),
    borda = c("1;1.5;;;;", "12;7;;;;")
  )
)

# Grava os arquivos e os dois ZIPs de cada mes
invisible(lapply(names(dataMonths), function(monthCode) {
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
}))
message("ZIPs do teste gravados em ", pathInput, ".")
