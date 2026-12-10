ReadSourceLayout <- function(sourceLayoutFile){

  ## Le o layout com cabecalho
  layoutData <- DuckdbGetQuery(TemplateRender(
    fileTemplate = "duckdb_select_LAYOUT_FILE.sql",
    tagsTemplate = list(tag_layout_file_path = sourceLayoutFile)
  ))

  ## Nomes das colunas na ordem do arquivo, em maiusculas
  columnNames <- toupper(trimws(layoutData[[1L]]))
  columnNames <- columnNames[!is.na(columnNames) & nzchar(columnNames)]

  ## Valida quantidade, repeticao e formato dos nomes
  if(length(columnNames) == 0L){
    cli_abort("Layout sem colunas: {.file {basename(sourceLayoutFile)}}.")
  }
  duplicatedNames <- unique(columnNames[duplicated(columnNames)])
  if(length(duplicatedNames) > 0L){
    cli_abort("Colunas repetidas no layout: {.val {duplicatedNames}}.")
  }
  invalidNames <- columnNames[!grepl("^[A-Z][A-Z0-9_#$]*$", columnNames)]
  if(length(invalidNames) > 0L){
    cli_abort("Nomes de coluna invalidos no layout: {.val {invalidNames}}.")
  }

  columnNames
}
####
## Fim
#
