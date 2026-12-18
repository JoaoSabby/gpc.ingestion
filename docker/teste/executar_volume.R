#' @title Teste de volume do IngestCurrent no Docker
#'
#' @description
#' Mede o tempo de cada nó e dos blocos mais demorados do pipeline com TXTs grandes, em
#' APPEND (`TST_MOVIMENTO`) e em MERGE (`TST_BORDA`), em dois tamanhos: 1 milhão de linhas em
#' 2027-01 e 5 milhões em 2027-02. No MERGE de 2027-02, as chaves de 2027-01 são atualizadas e
#' as demais, inseridas.
#'
#' @details
#' Roda depois do `executar_teste.R`, no mesmo ambiente, com a entrada vazia. As tabelas
#' pequenas de cada ZIP (`TST_CONTA` e `TST_CANAL`) vão junto, com poucas linhas válidas.
#' Os tempos saem no log do teste, pela `ShowPipelineTiming()`.
#'
#' @md
#'
#' @author
#' {{< include /authors/authors.qmd >}}

# Pacotes e funcoes do projeto
source("/soft/bdq/link/ufrgs/gpc.ingestion/_Setup.R")

# Funcoes auxiliares do roteiro de teste
source("docker/teste/WriteTestZip.R")
source("docker/teste/ComposeTestLayout.R")
source("docker/teste/dados_teste.R")
source("docker/teste/ComposeVolumeMovimentoLines.R")
source("docker/teste/ComposeVolumeBordaLines.R")
source("docker/teste/ShowPipelineTiming.R")

# Pasta de entrada dos ZIPs
pathInput <- "/soft/bdq/data/Entrada/extratoresantigos"

# Meses e tamanhos do teste de volume
volumeMonths <- tibble(
  dataReferencia = c("20270101", "20270201"),
  rowCount = c(1000000L, 5000000L)
)

# Linhas das tabelas pequenas de cada ZIP
contaLinesVolume <- c("1;A;12;20250115", "2;E;22;")
canalLinesVolume <- c("1;Agência", "2;Internet")

# Cada mes: grava os ZIPs, roda o IngestCurrent, confere as cargas e mostra os tempos
volumeResults <- pmap(
  .l = volumeMonths,
  .f = function(dataReferencia, rowCount){
    # Linhas das tabelas de volume
    movimentoLines <- ComposeVolumeMovimentoLines(
      dataReferencia = dataReferencia,
      rowCount = rowCount
    )
    bordaLines <- ComposeVolumeBordaLines(
      dataReferencia = dataReferencia,
      rowCount = rowCount
    )

    # ZIPs do mes, com os nomes de arquivo do padrao do config.yaml
    message("\n#### Volume: mes ", dataReferencia, ", ", rowCount, " linhas em APPEND e MERGE")
    WriteTestZip(
      zipPath = file.path(pathInput, paste0("bdqv01_", dataReferencia, ".zip")),
      zipFiles = set_names(
        x = list(
          contaLinesVolume,
          ComposeTestLayout(layoutConta, contaLinesVolume, dataReferencia),
          bordaLines,
          ComposeTestLayout(layoutBorda, bordaLines, dataReferencia)
        ),
        nm = paste0(c("tstv01_", "tstv01_", "tstv03_", "tstv03_"), dataReferencia,
          c(".txt", "_layout.txt"))
      )
    )
    WriteTestZip(
      zipPath = file.path(pathInput, paste0("bdqv02_", dataReferencia, ".zip")),
      zipFiles = set_names(
        x = list(
          canalLinesVolume,
          ComposeTestLayout(layoutCanal, canalLinesVolume, dataReferencia),
          movimentoLines,
          ComposeTestLayout(layoutMovimento, movimentoLines, dataReferencia)
        ),
        nm = paste0(c("tstv02_", "tstv02_", "tstv04_", "tstv04_"), dataReferencia,
          c(".txt", "_layout.txt"))
      )
    )

    # Carga do mes, com o tempo de relogio da task
    ingestStart <- Sys.time()
    ingestResult <- IngestCurrent()
    ingestSeconds <- as.numeric(Sys.time()) - as.numeric(ingestStart)
    print(ingestResult)
    message("IngestCurrent do mês ", dataReferencia, " em ", round(ingestSeconds), " s.")

    # Todas as tabelas concluidas
    stopifnot(all(ingestResult$LOAD_STATUS == "COMPLETE"))

    # Linhas das tabelas de volume no Oracle: o APPEND tem o mes inteiro e o MERGE tem todas
    # as chaves do mes
    volumeCheck <- DuckdbOracleQuery(paste0(
      "SELECT ",
      "(SELECT COUNT(*) FROM BDQ.TST_MOVIMENTO WHERE DATA_REFERENCIA = DATE '",
      ymd(dataReferencia), "') AS N_MOVIMENTO, ",
      "(SELECT COUNT(*) FROM BDQ.TST_BORDA WHERE CHAVE <= ", rowCount,
      " AND VALOR_N = CHAVE + ", as.integer(stri_sub(dataReferencia, 5L, 6L)),
      " / 100) AS N_BORDA ",
      "FROM DUAL"
    ))
    print(volumeCheck, row.names = FALSE)
    stopifnot(
      volumeCheck$N_MOVIMENTO == rowCount,
      volumeCheck$N_BORDA == rowCount
    )

    # Tempos dos nos e dos blocos do mes
    monthTimes <- ShowPipelineTiming(
      dataReferencia = ymd(dataReferencia),
      rowCount = rowCount
    )

    # Retorna os tempos do mes
    return(monthTimes)
  }
)

message("\nTESTE DE VOLUME CONCLUIDO: as cargas conferem e os tempos estão acima.")

####
## Fim
#
