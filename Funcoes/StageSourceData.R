StageSourceData <- function(sourceDataFile, sourceLayout, ingestionContext){

  ## Uma coluna VARCHAR por campo do layout, na ordem do arquivo
  tableName <- ingestionContext$TABLE_NAME
  stageTags <- list(
    tag_table_name = tableName,
    tag_txt_file_path = sourceDataFile$FILE_PATH,
    tag_line_delimiter = intToUtf8(31L),
    tag_field_delimiter = ";",
    tag_column_expressions = paste(
      sprintf('FIELDS[%d] AS "%s"', seq_along(sourceLayout), sourceLayout),
      collapse = ",\n  "
    )
  )

  ## Le em UTF-8; somente erro de codificacao leva a releitura em CP1252
  fileEncoding <- tryCatch(
    {
      DuckdbExecute(TemplateRender(
        fileTemplate = "duckdb_create_TABLE_STAGE.sql",
        tagsTemplate = c(stageTags, list(tag_file_encoding = "utf-8"))
      ))
      "UTF-8"
    },
    error = function(readError){
      if(!grepl("invalid unicode", conditionMessage(readError), ignore.case = TRUE)){
        stop(readError)
      }
      DuckdbExecute(TemplateRender(
        fileTemplate = "duckdb_create_TABLE_STAGE.sql",
        tagsTemplate = c(stageTags, list(tag_file_encoding = "CP1252"))
      ))
      "CP1252"
    }
  )

  ## R1: linhas consecutivas de 1 ate a ultima, arquivo nao vazio
  stageCount <- DuckdbGetQuery(TemplateRender(
    fileTemplate = "duckdb_select_TABLE_STAGE_COUNT.sql",
    tagsTemplate = list(tag_table_name = tableName)
  ))
  nRows <- as.numeric(stageCount$N_ROWS)
  if(nRows == 0 || nRows != as.numeric(stageCount$N_LAST_LINE)){
    cli_abort(paste(
      "R1: linhas lidas ({nRows}) diferem da ultima linha ({stageCount$N_LAST_LINE})",
      "ou arquivo vazio."
    ))
  }

  list(
    TABLE_NAME = tableName,
    STAGE_TABLE = sprintf("%s_STAGE", tableName),
    MANIFEST = list(
      SOURCE_FILE = sourceDataFile$SOURCE_FILE,
      FILE_SHA256 = sourceDataFile$FILE_SHA256,
      FILE_SIZE_BYTES = sourceDataFile$FILE_SIZE_BYTES,
      FILE_ENCODING = fileEncoding,
      TOTAL_ROW_COUNT = nRows
    )
  )
}
####
## Fim
#
