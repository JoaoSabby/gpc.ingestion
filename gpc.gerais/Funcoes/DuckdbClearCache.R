DuckdbClearCache <- function(){

  ## Descarta o catalogo remoto guardado pelo cliente quack, para enxergar as tabelas criadas
  ## por outros processos
  DuckdbGetQueryTemplate(
    fileTemplate = "duckdb_select_QUACK_CLEAR_CACHE.sql",
    logger = FALSE
  )

  # Retorna sem valor
  return(invisible(NULL))
}
####
## Fim
#
