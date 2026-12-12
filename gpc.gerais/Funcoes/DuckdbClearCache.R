DuckdbClearCache <- function(){

  ## Descarta o catalogo remoto guardado pelo cliente quack, para enxergar as tabelas criadas
  ## por outros processos
  DuckdbGetQuery(TemplateRead(fileTemplate = "duckdb_select_QUACK_CLEAR_CACHE.sql"))

  # Retorna sem valor
  return(invisible(NULL))
}
####
## Fim
#
