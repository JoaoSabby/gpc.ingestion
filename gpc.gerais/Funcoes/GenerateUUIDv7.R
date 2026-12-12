GenerateUUIDv7 <- function(){

  ## Gera um identificador UUIDv7 (RFC 9562) em texto minusculo
  uuidV7 <- DuckdbGetQuery(TemplateRead(fileTemplate = "duckdb_select_UUIDV7.sql"))$ID

  # Retorna o identificador
  return(uuidV7)
}
####
## Fim
#
