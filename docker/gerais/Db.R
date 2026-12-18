Db <- function(tableName, schemaName = NULL, driverOracle = getOption("oracle_r", "duckdb_ROracle"), exibirTabela = TRUE){

  ## Substituto de teste da Db corporativa: le tudo pelo catalogo ora, porque no Docker o
  ## ora_bulk e so o secret do COPY; driverOracle e exibirTabela sao ignorados. A Db
  ## corporativa usa ora_bulk no duckdb_oraduck, ora no duckdb_oracle e nenhum no ROracle
  catalogName <- "ora"

  ## Monta o identificador da tabela; sem schema, o schema do projeto
  if(is.null(schemaName)){
    schemaName <- Sys.getenv("ORACLE_DB_NAME")
  }

  # Catalogo, schema e tabela
  tableId <- Id(
    catalog = catalogName,
    schema = schemaName,
    table = tableName
  )

  ## Le a tabela preguicosa do dbplyr
  oracleTable <- tbl(
    src = DuckdbConnection(),
    from = tableId
  )

  # Retorna a tabela preguicosa do dbplyr
  return(oracleTable)
}
####
## Fim
#
