ReadSourceLayout <- function(sourceLayoutFile){

  ## Le o layout com cabecalho, todas as colunas como texto
  layoutTable <- DuckdbGetQueryTemplate(
    fileTemplate = "duckdb_select_LAYOUT_FILE.sql",
    tagsTemplate = list(tag_layout_file_path = sourceLayoutFile$FILE_PATH)
  )

  ## Extrai os nomes das colunas na ordem do arquivo

  # Primeira coluna do layout, sem espacos nas pontas e em maiusculas
  columnNames <- str_to_upper(str_trim(layoutTable[[1L]]))

  # Remove linhas vazias do layout
  columnNames <- columnNames[!is.na(columnNames) & nzchar(columnNames)]

  ## Valida quantidade, repeticao e formato dos nomes

  # Nome do arquivo para as mensagens
  layoutFileName <- sourceLayoutFile$SOURCE_FILE

  # Interrompe quando o layout nao tem colunas
  if(length(columnNames) == 0L){
    cli_abort("Layout sem colunas: {.file {layoutFileName}}.")
  }

  # Nomes que aparecem mais de uma vez
  duplicatedNames <- unique(columnNames[duplicated(columnNames)])

  # Interrompe quando ha nomes repetidos
  if(length(duplicatedNames) > 0L){
    cli_abort("Colunas repetidas no layout {.file {layoutFileName}}: {.val {duplicatedNames}}.")
  }

  # Nomes fora do padrao de identificador do Oracle
  invalidNames <- columnNames[!grepl("^[A-Z][A-Z0-9_#$]*$", columnNames)]

  # Interrompe quando ha nomes invalidos
  if(length(invalidNames) > 0L){
    cli_abort("Nomes inválidos no layout {.file {layoutFileName}}: {.val {invalidNames}}.")
  }

  ## Monta as colunas do arquivo de dados, uma linha por coluna
  sourceDataLayout <- tibble(COLUMN_NAME = columnNames)

  # Retorna as colunas na ordem do arquivo de dados
  return(sourceDataLayout)
}
####
## Fim
#
