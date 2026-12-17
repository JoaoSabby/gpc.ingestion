#' @title Ingerir as tabelas do mês corrente
#'
#' @usage
#' IngestCurrent(resultPanel = TRUE)
#'
#' @description
#' Executa a ingestão do mês corrente: carrega a configuração, trava a ingestão, monta
#' a lista de ZIPs da entrada, registra a execução e roda um pipeline \code{targets}
#' por tabela, em sequência, arquivando os ZIPs quando todas as tabelas concluem. Ao fim,
#' pode gerar o Painel Global.
#'
#' @details
#' A configuração é limpa por \code{ConfigReset()} e gravada por
#' \code{\link{ConfigPipeline}}. Em seguida, a trava de \code{\link{CreateIngestionLock}}
#' é criada em \code{<path_store>/pipeline.lock} e liberada por
#' \code{on.exit(DirDelete(lockPath))}. Sem ZIP na entrada, a função devolve
#' \code{FALSE}. O período corrente é definido por \code{\link{DefineIngestCurrent}}, e as
#' tabelas qualificadas, por \code{\link{ComposeIngestionTableList}}; a tabela que já tem
#' manifesto \code{CONCLUDED} no mês em \code{DI_INGEST_MANIFEST} não entra no pipeline.
#' A execução recebe um UUID v7 (\code{ingest_run_id}); o processo \code{IngestCurrent}
#' fica em \code{ingest_process} para o log do pipeline. Cada tabela é processada por
#' \code{\link{RunPipeline}}, uma por vez. Se alguma tabela falhar, os ZIPs permanecem
#' na entrada e a função interrompe com \code{cli_abort()}; caso contrário,
#' \code{\link{ArchiveCurrentSourceZips}} os arquiva.
#'
#' Com \code{resultPanel}, \code{\link{CreateGlobalPanel}} grava o Painel
#' Global em \code{path_report}, depois dos pipelines e antes da interrupção por falha,
#' de modo que ele também é atualizado quando alguma tabela falha. O Painel Ingestion
#' de cada tabela é gerado no próprio pipeline (\code{\link{CreateIngestionPanel}}).
#' A falha do painel vira aviso e não interrompe a ingestão.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(IngestCurrent, code = FALSE), "IngestCurrent")`
#'
#' @param resultPanel Lógico escalar: gera o Painel Global da ingestão (padrão:
#'   \code{TRUE}).
#'
#' @return \code{tibble} com o resultado de cada tabela processada, ou \code{FALSE}
#'   quando não há ZIP na entrada.
#'
#' @seealso \code{\link{RunPipeline}}, \code{\link{IngestBackup}},
#'   \code{\link{BuildPipeline}}, \code{\link{CreateGlobalPanel}}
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
#' }
#'
#' @export
IngestCurrent <- function(resultPanel = TRUE){

  ## Inicializa e carga das configuracoes (config.yaml)

  # Limpa o armazenamento da configuracao
  ConfigReset()

  # Grava as configuracoes iniciais do projeto
  ConfigPipeline()

  ## Trava a ingestao antes de alterar a configuracao, que outra execucao pode estar usando

  # Pasta da trava, criada no store
  lockPath <- CreateIngestionLock(
    lockDescription = "IngestCurrent",
    lockPath = file.path(ConfigGet("path_store"), "pipeline.lock")
  )

  # Libera a trava ao final da ingestao, mesmo com erro
  on.exit(DirDelete(lockPath), add = TRUE)

  # Informa a trava criada
  cli_progress_message("Bloqueio de pipeline em execução em {col_yellow(lockPath)}")

  ## Monta tabela de zips para processar

  # Informa a busca dos ZIPs
  cli_progress_message(
    "Busca arquivos zips disponíveis para extração de txt das tabelas {.file ./config.yaml}"
  )

  # ZIPs disponiveis na entrada
  zipFilesTable <- GenerateZipFilesTable()

  # Informa a quantidade de ZIPs
  cli_progress_message("Há {nrow(zipFilesTable)} arquivos zip")

  # Lista os ZIPs encontrados
  cli_verbatim(col_silver(capture.output(print(
    x = zipFilesTable,
    n = Inf
  ))))

  # Se nao possui zips para processar
  if(nrow(zipFilesTable) == 0L){
    return(FALSE)
  }

  ## Definicao do periodo corrente de ingestao

  # Mes de referencia da ingestao
  dataReferencia <- DefineIngestCurrent(zipFilesTable)

  # Informa o mes de referencia
  cli_progress_message("Data de referência {col_yellow(dataReferencia)} para processamento")

  ## Tabelas que podem ser processadas

  # Tabelas ja concluidas no mes, que nao entram no pipeline
  concludedTables <- Db("DI_INGEST_MANIFEST") |>
    filter(
      INGEST_PHASE == "CONCLUDED",
      DATA_REFERENCIA == dataReferencia
    ) |>
    distinct(TABLE_CODE) |>
    collect()

  # Pasta do mes no store (AAAAMMDD)
  storeMonth <- str_remove_all(
    string = ConfigGet("data_referencia_edit"),
    pattern = "-"
  )

  # Tabelas com ZIP no mes, fora as concluidas, com o store de cada uma
  ingestionTableList <- ComposeIngestionTableList(zipFilesTable) |>
    anti_join(
      y = concludedTables,
      by = "TABLE_CODE"
    ) |>
    mutate(
      STORE_PIPELINE = file.path(
        ConfigGet("path_store"),
        storeMonth,
        TABLE_NAME
      )
    )

  # Informa a quantidade de tabelas
  cli_progress_message(
    "Há {col_yellow(nrow(ingestionTableList))} tabela(?s) para processamento"
  )

  ## Registro da execucao

  # Grava o processo, que identifica a execucao no log do pipeline
  ConfigSet(
    configKey = "ingest_process",
    configValue = "IngestCurrent"
  )

  # Identificador UUIDv7 gerado no DuckDB
  ingestRunId <- DuckdbGetQueryTemplate("duckdb_select_UUIDV7.sql")$ID

  # Informa o identificador da execucao
  cli_progress_message("ID de execução {col_yellow(ingestRunId)}")

  # Grava o identificador no armazenamento da configuracao
  ConfigSet(
    configKey = "ingest_run_id",
    configValue = ingestRunId
  )

  # Informa o mes e a execucao
  cli_inform("IngestCurrent do mês {ConfigGet('data_referencia_edit')}; execução {ingestRunId}.")

  ## Processamento do pipeline de cada ingestao de tabela

  # Uma tabela por elemento, pelo nome da tabela
  ingestionTables <- split(
    x = ingestionTableList,
    f = ingestionTableList$TABLE_NAME
  )

  # Primeira tabela da lista, usada na depuracao
  ingestionTable <- ingestionTables[[1L]]

  # Pipeline de cada tabela, em sequencia; o erro fatal interrompe a ingestao
  ingestionResults <- tryCatch(
    expr = map(
      .x = ingestionTables,
      .f = RunPipeline
    ) |>
      bind_rows(),
    error = function(erro){
      stop(
        glue("
          ERRO FATAL no processamento dos pipelines das tabelas
          {conditionMessage(erro)}
        "),
        call. = TRUE
      )
    }
  )

  # Adiciona o identificador da execucao
  ingestionResults$ID_DI_INGEST_RUN <- ingestRunId

  ## Gera o Painel Global; a falha do painel vira aviso e nao interrompe a ingestao
  if(resultPanel){
    CreateGlobalPanel()
  }

  ## Mantem os ZIPs na entrada quando alguma tabela falhou

  # Quantidade de tabelas com falha
  failCount <- sum(ingestionResults$LOAD_STATUS == "FAIL")

  # Codigo e motivo de cada tabela com falha
  failDetails <- ingestionResults |>
    filter(
      LOAD_STATUS == "FAIL"
    ) |>
    mutate(
      FAIL_DETAIL = paste0(TABLE_CODE, ": ", MESSAGE)
    ) |>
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
