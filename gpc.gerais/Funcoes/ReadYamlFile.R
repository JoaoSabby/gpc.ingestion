ReadYamlFile <- function(yamlFile){

  ## Valida o arquivo
  if(!is.character(yamlFile) || length(yamlFile) != 1L || !file.exists(yamlFile)){
    cli_abort("Arquivo YAML inexistente: {.path {yamlFile}}.", call = caller_env())
  }

  ## Le o arquivo pela extensao yaml do motor de processamento
  DuckdbExecute("LOAD yaml")
  yamlData <- DuckdbGetQuery(TemplateRender(
    fileTemplate = "duckdb_select_YAML_FILE.sql",
    tagsTemplate = list(tag_yaml_file_path = gsub("'", "''", normalizePath(yamlFile), fixed = TRUE))
  ))
  if(nrow(yamlData) != 1L){
    cli_abort("O YAML {.path {yamlFile}} deve ter um unico documento.", call = caller_env())
  }

  ## Devolve as chaves como lista de valores simples
  lapply(as.list(yamlData), function(yamlValue) unlist(yamlValue))
}
####
## Fim
#
