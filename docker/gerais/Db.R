Db <- function(tableName, exibirTabela = TRUE, driverOracle = getOption("oracle_r", "duckdb_ROracle")){

  # Substituto de teste da Db corporativa: le a tabela do esquema BDQ pelo catalogo ora do
  # DuckDB (equivale ao driver duckdb_oracle); exibirTabela e driverOracle sao ignorados
  oracleTable <- tbl(DuckdbConnection(), I(paste0("ora.BDQ.", tableName)))

  # Retorna a tabela preguicosa do dbplyr
  return(oracleTable)
}
####
## Fim
#
