#' @title Ingerir as tabelas do mês corrente
#'
#' @usage
#' IngestCurrent(monitorProcess = TRUE, resultReport = TRUE, resultPanel = TRUE)
#'
#' @description
#' Executa a ingestão do mês corrente: trava a ingestão, carrega a configuração, monta
#' a lista de ZIPs da entrada, registra a execução e roda um pipeline \code{targets}
#' por tabela, em sequência, arquivando os ZIPs quando todas as tabelas concluem. Pode
#' abrir o monitor da execução e, ao fim, exibir o relatório e gerar o painel HTML.
#'
#' @details
#' A trava de \code{\link{CreateIngestionLock}} é criada antes de qualquer alteração na
#' configuração e liberada por \code{on.exit()}. A configuração é limpa por
#' \code{ConfigReset()} e gravada por \code{\link{ConfigPipeline}}. Sem ZIP na entrada,
#' a função devolve \code{FALSE}. O período corrente é definido por
#' \code{\link{DefineIngestCurrent}}, e as tabelas qualificadas, por
#' \code{\link{ComposeIngestionTableList}}. A execução recebe um UUID v7
#' (\code{ingest_run_id}), gravado em \code{DI_INGEST_RUN} por
#' \code{\link{Publish_DI_INGEST_RUN}}; o processo \code{IngestCurrent} fica em
#' \code{ingest_process} para o log do pipeline. Cada tabela é processada por
#' \code{\link{RunPipeline}}, uma por vez. Se alguma tabela falhar, os ZIPs permanecem
#' na entrada e a função interrompe com \code{cli_abort()}; caso contrário,
#' \code{\link{ArchiveCurrentSourceZips}} os arquiva.
#'
#' Com \code{monitorProcess}, \code{\link{StartPipelineMonitor}} abre, antes dos
#' pipelines, o monitor ao vivo (uma unidade por tabela, no endereço \code{visual_host}
#' e na porta \code{visual_port}), encerrado por \code{\link{StopPipelineMonitor}} no
#' \code{on.exit()}. Com \code{resultReport}, \code{\link{ShowIngestionReport}} exibe o
#' resultado de cada tabela no console. Com \code{resultPanel},
#' \code{\link{CreateIngestionDashboard}} grava o painel HTML em \code{path_report}.
#' O relatório e o painel rodam depois dos pipelines e antes da interrupção por falha,
#' de modo que também aparecem quando alguma tabela falha. A falha do monitor ou do
#' painel vira aviso e não interrompe a ingestão.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(IngestCurrent, code = FALSE), "IngestCurrent")`
#'
#' @param monitorProcess Lógico escalar: abre o monitor ao vivo da execução (padrão:
#'   \code{TRUE}).
#' @param resultReport Lógico escalar: exibe o resultado de cada tabela no console
#'   (padrão: \code{TRUE}).
#' @param resultPanel Lógico escalar: gera o painel HTML da ingestão (padrão:
#'   \code{TRUE}).
#'
#' @return \code{tibble} com o resultado de cada tabela processada, ou \code{FALSE}
#'   quando não há ZIP na entrada.
#'
#' @seealso \code{\link{RunPipeline}}, \code{\link{IngestBackup}},
#'   \code{\link{BuildPipeline}}, \code{\link{CreateIngestionDashboard}},
#'   \code{\link{ShowIngestionReport}}, \code{\link{StartPipelineMonitor}}
#'
#' @references
#' Landau, W. M. (2021). The targets R package: a dynamic Make-like function-oriented
#' pipeline toolkit for reproducibility and high-performance computing. Journal of Open
#' Source Software, 6(57), 2959. \url{https://doi.org/10.21105/joss.02959}
#'
#' DAMA International (2017). DAMA-DMBOK: Data Management Body of Knowledge, 2nd ed.,
#' cap. 8 (Data Integration and Interoperability). Technics Publications.
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' ingestionResults <- IngestCurrent()
#'
#' # Sem o monitor ao vivo
#' ingestionResults <- IngestCurrent(monitorProcess = FALSE)
#' }
#'
#' @export
IngestCurrent <- function(monitorProcess = TRUE, resultReport = TRUE, resultPanel = TRUE){

  ## Trava a ingestao antes de alterar a configuracao, que outra execucao pode estar usando

  # Arquivo de bloqueio, com a pasta do store lida direto do arquivo de configuracao
  lockPath <- CreateIngestionLock(
    lockDescription = "IngestCurrent",
    lockPath = file.path(ReadYamlFile("config.yaml")$path_store, "pipeline.lock")
  )
  on.exit(unlink(lockPath, recursive = TRUE), add = TRUE)

  ## Limpa o armazenamento da configuracao
  ConfigReset()

  ## Grava as configuracoes iniciais do projeto
  ConfigPipeline()

  ## Monta tabela de zips para processar
  zipFilesTable <- GenerateZipFilesTable()

  # Se nao possui zips para processar
  if(nrow(zipFilesTable) == 0L){
    return(FALSE)
  }

  ## Definicao do periodo corrente de ingestao
  DefineIngestCurrent(zipFilesTable)

  ## Tabelas qualificadas com o ZIP do mes na entrada
  ingestionTableList <- ComposeIngestionTableList(zipFilesTable) |>
    mutate(
      STORE_PIPELINE = file.path(
        ConfigGet("path_store"),
        TABLE_CODE,
        str_remove_all(ConfigGet("data_referencia_edit"), "-")
      )
    )

  ## Registro da execucao

  # Identificador UUIDv7 gerado no DuckDB
  ingestRunId <- DuckdbGetQueryTemplate("duckdb_select_UUIDV7.sql")$ID

  # Grava o identificador no armazenamento da configuracao
  ConfigSet(
    configKey   = "ingest_run_id",
    configValue = ingestRunId
  )

  # Grava o processo, que identifica a execucao no log do pipeline
  ConfigSet(
    configKey   = "ingest_process",
    configValue = "IngestCurrent"
  )

  # Registra a execucao no Oracle, antes dos pipelines das tabelas
  Publish_DI_INGEST_RUN(
    ingestRunId = ingestRunId,
    sourceKind  = "CURRENT",
    runReason   = "NEW_MONTH"
  )

  # Informa o mes e a execucao
  cli_inform("IngestCurrent do mês {ConfigGet('data_referencia_edit')}; execução {ingestRunId}.")

  ## Abre o monitor da execucao; a falha dele vira aviso e nao interrompe a ingestao
  if(monitorProcess){

    # Uma unidade por tabela, com o store do mes
    monitorUnits <- ingestionTableList |>
      mutate(
        UNIT_LABEL = TABLE_CODE,
        UNIT_DETAIL = ConfigGet("data_referencia_edit")
      )

    # Servidor do monitor em processo proprio; sem servidor, NULL
    monitorServer <- tryCatch(
      expr = StartPipelineMonitor(
        monitorUnits = monitorUnits,
        monitorTitle = "IngestCurrent",
        unitTitle = "Tabelas",
        visualHost = ConfigGet("visual_host"),
        visualPort = ConfigGet("visual_port")
      ),
      error = function(monitorError){

        # Mensagem do erro
        errorMessage <- conditionMessage(monitorError)

        # Avisa sem interromper a ingestao
        cli_warn("O monitor da execução não foi aberto: {errorMessage}")

        # Retorna sem servidor
        return(NULL)
      }
    )
    on.exit(StopPipelineMonitor(monitorServer), add = TRUE)
  }

  ## Processamento do pipeline de cada ingestao de tabela
  ingestionResults <- map(
    .x = split(ingestionTableList, seq_row(ingestionTableList)),
    .f = RunPipeline
  ) |>
    bind_rows()

  # Adiciona o identificador da execucao
  ingestionResults$ID_DI_INGEST_RUN <- ingestRunId

  ## Exibe o resultado de cada tabela no console
  if(resultReport){
    ShowIngestionReport(ingestionResults)
  }

  ## Gera o painel HTML; a falha do painel vira aviso e nao interrompe a ingestao
  if(resultPanel){
    CreateIngestionDashboard(ingestionResults)
  }

  ## Mantem os ZIPs na entrada quando alguma tabela falhou

  # Quantidade de tabelas com falha
  failCount <- sum(ingestionResults$LOAD_STATUS == "FAIL")

  # Codigo e motivo de cada tabela com falha
  failDetails <- ingestionResults |>
    filter(LOAD_STATUS == "FAIL") |>
    mutate(FAIL_DETAIL = paste0(TABLE_CODE, ": ", MESSAGE)) |>
    pull(FAIL_DETAIL) |>
    str_flatten(collapse = "; ")

  # Interrompe sem transferir os ZIPs para o backup
  if(failCount > 0L){
    cli_abort(
      "Ingestão com {failCount} falha{?s}; os ZIPs permanecem na entrada. {failDetails}",
      call = caller_env()
    )
  }

  # Transfere zip em backup
  ArchiveCurrentSourceZips(zipFilesTable)

  # Retorna resultdos do pipeline
  return(ingestionResults)
}
####
## Fim
#
