#' @title Simulação de histórico para o painel
#'
#' @description
#' Simula oito meses de histórico depois do teste integrado, com dados fictícios, para
#' exercitar o painel de ingestão.
#'
#' @details
#' Executado depois do `executar_teste.R`. Um mês por vez: grava os ZIPs e executa a
#' carga do mês pela `IngestCurrent()`, como em produção.
#'
#' @references
#' Nenhuma referência verificável identificada.
#'
#' @md
#'
#' @author
#' {{< include /authors/authors.qmd >}}

# Pacotes e funcoes do projeto
source("_Setup.R")

# Historico simulado para o painel: oito meses depois do teste integrado, com dados ficticios.
# Executar depois do executar_teste.R; cada mes passa pela IngestCurrent, como em producao.
set.seed(20261210)
pathInput <- "/soft/bdq/data/Entrada/extratoresantigos"
simulatedMonths <- format(seq(as.Date("2026-11-01"), by = "month", length.out = 8), "%Y%m")
layoutConta <- c("CAMPO;TIPO", "SEQUENCIA_CLIENTE;N", "COD_SITUACAO;C", "VALOR;N",
  "DATA_ABERTURA;D", "OBS_EXTRA;C")
layoutCanal <- c("CAMPO", "COD_CANAL", "DESC_CANAL")
layoutBorda <- c("CAMPO", "CHAVE", "VALOR_N", "INSTANTE", "DATA_D", "TEXTO", "TEXTO2")

# Um mes por vez: grava os ZIPs e executa a carga do mes
invisible(lapply(seq_along(simulatedMonths), function(monthIndex){
  monthCode <- simulatedMonths[monthIndex]
  rowCount <- 280L + 15L * monthIndex

  # Mes ja arquivado no backup foi carregado; ZIP ja na entrada e uma carga a retomar
  if(dir.exists(file.path("/soft/bdq/backup/csv", paste0(monthCode, "01")))){
    return(invisible(NULL))
  }
  if(file.exists(file.path(pathInput, sprintf("bdqv01_%s01.zip", monthCode)))){
    message("\n#### Historico simulado: retomada do mes ", monthCode)
    return(IngestCurrent())
  }

  # TST_CONTA: no sexto mes a media do valor sobe e os nulos da data aumentam
  hasShift <- monthIndex == 6L
  contaValues <- round(rlnorm(rowCount, meanlog = if(hasShift) 5.2 else 4.5, sdlog = 0.6), 2)
  contaDates <- format(as.Date("2024-01-01") + sample(0:700, rowCount, replace = TRUE))
  contaDates[runif(rowCount) < (if(hasShift) 0.35 else 0.05)] <- ""
  contaStatus <- sample(c("A", "E", "X", "AA"), rowCount, replace = TRUE,
    prob = c(0.80, 0.17, 0.02, 0.01))
  contaValueText <- sub(".", ",", sprintf("%.2f", contaValues), fixed = TRUE)
  contaValueText[runif(rowCount) < 0.01] <- "abc"
  contaLines <- sprintf("%d;%s;%s;%s;obs", seq_len(rowCount), contaStatus, contaValueText,
    contaDates)
  shortLines <- sample(seq_len(rowCount), 2L)
  contaLines[shortLines] <- sprintf("%d;A", shortLines)

  # TST_CANAL e TST_BORDA (MERGE): o lote cresce a cada mes
  canalLines <- c("1;Agência", "2;Internet", "3;Caixa eletrônico", "4;Correspondente",
    sprintf("%d;Canal %d", 4L + seq_len(monthIndex), 4L + seq_len(monthIndex)))
  bordaLines <- c("1;1.5;2026-01-01 10:00:00.123;2026-01-01;abcd;ok", "2;1.12345678901;;;;",
    "6;2;;;ééééé;", sprintf("%d;%.3f;;;;", 100L + seq_len(5L + monthIndex),
      runif(5L + monthIndex, 1, 9)))

  # ZIPs do mes na entrada
  pathMonth <- file.path(tempdir(), monthCode)
  dir.create(pathMonth, showWarnings = FALSE)
  writeLines(contaLines, file.path(pathMonth, "tstv01.txt"))
  writeLines(layoutConta, file.path(pathMonth, "tstv01_layout.csv"))
  writeLines(bordaLines, file.path(pathMonth, "tstv03.txt"))
  writeLines(layoutBorda, file.path(pathMonth, "tstv03_layout.csv"))
  writeLines(iconv(canalLines, "UTF-8", "CP1252"), file.path(pathMonth, "tstv02.txt"),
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
  unlink(pathMonth, recursive = TRUE)

  # Carga do mes
  message("\n#### Historico simulado: mes ", monthCode)
  IngestCurrent()
}))
message("\nHISTORICO SIMULADO CONCLUIDO.")
####
## Fim
#
