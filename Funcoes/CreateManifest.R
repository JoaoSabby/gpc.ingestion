#' @title Registrar a entrega no manifesto
#'
#' @usage
#' CreateManifest(workSchema, sourceDataFile)
#'
#' @description
#' Grava na `BDQ.DI_INGEST_MANIFEST` a entrega da tabela no mês, na fase `EXTRACTED`,
#' e devolve a chave do manifesto para os nós seguintes.
#'
#' @details
#' A chave do manifesto é um UUIDv7 gerado no DuckDB. A execução vem de
#' `ConfigGet("ingest_run_id")`.
#'
#' No modo MERGE, a função lê a última entrega `CONCLUDED` da tabela. Quando o TXT tem
#' o mesmo `FILE_SHA256` dessa entrega, o manifesto já nasce `CONCLUDED`, ligado à
#' entrega original por `ID_DI_INGEST_MANIFEST_ORIGINAL`; a pasta dos TXT extraídos e o
#' schema `dk.INGESTION` são apagados e `ConfigSet("pipeline_concluded")` recebe `TRUE`.
#' Os nós seguintes são dispensados pela \code{\link{HookOuterOperation}}, e a
#' \code{\link{ReadIngestionResult}} conclui a tabela pelo manifesto.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(CreateManifest, code = FALSE), "CreateManifest")`
#'
#' @param workSchema `tibble` devolvido por \code{\link{CreateWorkSchema}}.
#' @param sourceDataFile `tibble` devolvido por \code{\link{ExtractSourceDataFile}},
#'   com `FILE_PATH` e `FILE_SHA256` do TXT de dados.
#'
#' @return `tibble` de uma linha com `TABLE_CODE`, `DATA_REFERENCIA`, `TABLE_NAME`,
#'   `LOAD_MODE`, `SOURCE_ZIP`, `LAYOUT_ENTRY`, `ID_DI_INGEST_RUN` e
#'   `ID_DI_INGEST_MANIFEST`.
#'
#' @seealso \code{\link{PublishManifest}}, \code{\link{ReadIngestionResult}},
#'   \code{\link{HookOuterOperation}}
#'
#' @references
#' Davis, K., Peabody, B. e Leach, P. (2024). RFC 9562: Universally Unique IDentifiers
#' (UUIDs). \url{https://www.rfc-editor.org/rfc/rfc9562}
#'
#' DAMA International (2017). DAMA-DMBOK: Data Management Body of Knowledge, 2. ed.,
#' cap. 8 (Data Integration and Interoperability). Technics Publications.
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' ingestManifest <- CreateManifest(
#'   workSchema = workSchema,
#'   sourceDataFile = sourceDataFile
#' )
#' }
#'
#' @export
CreateManifest <- function(workSchema, sourceDataFile){

  ## Monta a chave da entrega
  LoggerPipelineBlock("Monta a chave da entrega")

  # Identificador da execucao
  ingestRunId <- ConfigGet("ingest_run_id")

  # Identificador UUIDv7 do manifesto gerado no DuckDB
  manifestId <- DuckdbGetQueryTemplate("duckdb_select_UUIDV7.sql")$ID

  ## Localiza, no MERGE, a ultima entrega concluida da tabela
  LoggerPipelineBlock("Localiza, no MERGE, a ultima entrega concluida da tabela")

  # Ultimo manifesto concluido; vazio no APPEND ou sem entrega anterior
  lastManifest <- tibble(
    ID_DI_INGEST_MANIFEST = character(0L),
    FILE_SHA256 = character(0L),
    ID_DI_INGEST_MANIFEST_ORIGINAL = character(0L)
  )

  # No MERGE, le o ultimo manifesto concluido pelo UUIDv7, ordenado no tempo
  if(identical(
    x = workSchema$LOAD_MODE,
    y = "MERGE"
  )){
    lastManifest <- Db(
      tableName = "DI_INGEST_MANIFEST",
      exibirTabela = FALSE
    ) |>
      filter(
        TABLE_CODE == !!workSchema$TABLE_CODE,
        INGEST_PHASE == "CONCLUDED"
      ) |>
      arrange(desc(ID_DI_INGEST_MANIFEST)) |>
      head(1L) |>
      select(
        ID_DI_INGEST_MANIFEST,
        FILE_SHA256,
        ID_DI_INGEST_MANIFEST_ORIGINAL
      ) |>
      DbCollect()
  }

  ## Define a fase inicial: arquivo igual ao da ultima entrega conclui sem carga
  LoggerPipelineBlock("Define a fase inicial: arquivo igual ao da ultima entrega conclui sem carga")

  # Tabela com entrega concluida anterior no MERGE
  hasLastManifest <- (nrow(lastManifest) == 1L)

  # Arquivo de dados igual ao da ultima entrega concluida da tabela
  isSameFile <- hasLastManifest && identical(
    x = lastManifest$FILE_SHA256,
    y = sourceDataFile$FILE_SHA256
  )

  # Fase padrao: arquivo extraido, sem entrega de origem
  ingestPhase <- "EXTRACTED"

  # Manifesto que carregou o arquivo, no SQL; nulo quando a entrega segue a carga
  originalManifestSql <- "NULL"

  # Arquivo igual: conclui apontando o manifesto que carregou o arquivo, que e o de origem
  # da ultima entrega quando ela tambem foi concluida sem carga
  if(isSameFile){
    ingestPhase <- "CONCLUDED"
    originalManifestSql <- paste0(
      "'",
      fcoalesce(
        lastManifest$ID_DI_INGEST_MANIFEST_ORIGINAL,
        lastManifest$ID_DI_INGEST_MANIFEST
      ),
      "'"
    )
  }

  ## Registra a entrega da tabela no mes, sem contagens
  LoggerPipelineBlock("Registra a entrega da tabela no mes, sem contagens")
  DuckdbOracleExecuteTemplate(
    fileTemplate = "oracle_insert_DI_INGEST_MANIFEST.sql",
    tagsTemplate = list(
      tag_ingest_run_id = ingestRunId,
      tag_manifest_id = manifestId,
      tag_table_code = workSchema$TABLE_CODE,
      tag_data_referencia = workSchema$DATA_REFERENCIA,
      tag_ingest_phase = ingestPhase,
      tag_source_zip = stri_replace_all_fixed(
        str = workSchema$SOURCE_ZIP,
        pattern = "'",
        replacement = "''"
      ),
      tag_zip_sha256 = workSchema$ZIP_SHA256,
      tag_source_file = stri_replace_all_fixed(
        str = sourceDataFile$SOURCE_FILE,
        pattern = "'",
        replacement = "''"
      ),
      tag_file_sha256 = sourceDataFile$FILE_SHA256,
      tag_file_size_bytes = sourceDataFile$FILE_SIZE_BYTES,
      tag_manifest_original = originalManifestSql
    )
  )

  ## Registra o manifesto no log do pipeline
  LoggerPipelineBlock(
    blockDescription = "Registra o manifesto no log do pipeline",
    ID_DI_INGEST_MANIFEST = manifestId,
    INGEST_PHASE = ingestPhase,
    FILE_SHA256 = sourceDataFile$FILE_SHA256
  )

  ## Arquivo igual: apaga o que o processo criou ate aqui e marca o pipeline como concluido;
  ## os nos seguintes, inclusive a DropWorkTables, sao dispensados pela HookOuterOperation, e
  ## ReadIngestionResult conclui a tabela pelo manifesto
  LoggerPipelineBlock(paste(
    "Arquivo igual: apaga o que o processo criou ate aqui e marca o pipeline como concluido;",
    "os nos seguintes, inclusive a DropWorkTables, sao dispensados pela HookOuterOperation, e",
    "ReadIngestionResult conclui a tabela pelo manifesto"
  ))

  # Apaga a pasta dos TXT extraidos e o schema de trabalho quando o arquivo e igual; o
  # layout so e extraido depois do manifesto, entao a pasta tem apenas o TXT de dados
  if(isSameFile){
    DirDelete(file.path(tar_path_store(), "extracted_txt"))
    DuckdbExecuteTemplate(fileTemplate = "duckdb_drop_SCHEMA_INGESTION.sql")
  }

  # Marca o pipeline como concluido quando o arquivo e igual
  ConfigSet(
    configKey = "pipeline_concluded",
    configValue = isSameFile
  )

  ## Monta o manifesto da entrega: chave da carga, tabela, modo de carga, ZIP e layout a
  ## extrair e chave do manifesto
  LoggerPipelineBlock(paste(
    "Monta o manifesto da entrega: chave da carga, tabela, modo de carga, ZIP e layout a",
    "extrair e chave do manifesto"
  ))
  ingestManifest <- tibble(
    TABLE_CODE = workSchema$TABLE_CODE,
    DATA_REFERENCIA = workSchema$DATA_REFERENCIA,
    TABLE_NAME = workSchema$TABLE_NAME,
    LOAD_MODE = workSchema$LOAD_MODE,
    SOURCE_ZIP = workSchema$SOURCE_ZIP,
    LAYOUT_ENTRY = workSchema$LAYOUT_ENTRY,
    ID_DI_INGEST_RUN = ingestRunId,
    ID_DI_INGEST_MANIFEST = manifestId
  )

  # Retorna o manifesto da entrega
  return(ingestManifest)
}
####
## Fim
#
