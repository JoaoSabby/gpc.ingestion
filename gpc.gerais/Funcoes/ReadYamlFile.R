ReadYamlFile <- function(yamlFile){

  ## Valida o arquivo

  # Arquivo informado como um unico caminho existente
  isYamlFile <- is_string(yamlFile) && file.exists(yamlFile)

  # Interrompe quando o arquivo nao existe
  if(!isYamlFile){
    cli_abort("Arquivo YAML inexistente: {.path {yamlFile}}.", call = caller_env())
  }

  ## Le o arquivo pela extensao yaml do motor de processamento

  # Carrega a extensao yaml
  DuckdbExecute("LOAD yaml")

  # Caminho absoluto com aspas simples escapadas para o literal SQL
  yamlFilePath <- str_replace_all(
    string      = normalizePath(yamlFile),
    pattern     = fixed("'"),
    replacement = "''"
  )

  # Le o documento como uma linha com uma coluna por chave
  yamlData <- DuckdbGetQuery(TemplateRender(
    fileTemplate = "duckdb_select_YAML_FILE.sql",
    tagsTemplate = list(
      tag_yaml_file_path = yamlFilePath
    )
  ))

  # Interrompe quando o arquivo tem mais de um documento
  if(nrow(yamlData) != 1L){
    cli_abort("O YAML {.path {yamlFile}} deve ter um unico documento.", call = caller_env())
  }

  ## Converte as colunas em lista de valores simples
  yamlValues <- map(
    .x = as.list(yamlData),
    .f = unlist
  )

  # Retorna as chaves do arquivo com seus valores
  return(yamlValues)
}
####
## Fim
#
