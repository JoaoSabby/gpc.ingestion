ExtractSourceDataFile <- function(ingestionContext){

  ## Extrai do ZIP o arquivo de dados da tabela
  sourceDataPath <- ExtractZipEntry(
    zipPath = ingestionContext$SOURCE_ZIP,
    entryPattern = sprintf("^%s\\.txt$", ingestionContext$TABLE_CODE),
    pathExtract = ingestionContext$PATH_EXTRACT
  )
  fileSha256 <- FileSha256(sourceDataPath)

  ## APPEND: o mesmo arquivo ja carregado em outro mes e erro
  if(identical(ingestionContext$LOAD_MODE, "APPEND")){
    nLoaded <- as.numeric(DuckdbOracleQuery(TemplateRender(
      fileTemplate = "oracle_select_DI_LOAD_MANIFEST_HASH.sql",
      tagsTemplate = list(
        tag_table_code = ingestionContext$TABLE_CODE,
        tag_file_sha256 = fileSha256,
        tag_data_reference_date = format(ingestionContext$DATA_REFERENCIA)
      )
    ))$N_LOADED)
    if(nLoaded > 0){
      cli_abort(paste(
        "O arquivo {.file {basename(sourceDataPath)}} ja foi carregado em outro mes",
        "(SHA-256 {fileSha256})."
      ))
    }
  }

  list(
    FILE_PATH = sourceDataPath,
    SOURCE_FILE = basename(sourceDataPath),
    FILE_SHA256 = fileSha256,
    FILE_SIZE_BYTES = as.numeric(file.size(sourceDataPath))
  )
}
####
## Fim
#
