Db <- function(tableName, schemaName = NULL, exibirTabela = TRUE){

  ## Nome com ponto: tabela do DuckDB, catalogo antes do primeiro ponto e schema sempre main;
  ## catalogo vazio (".X") e o DuckDB local
  if(grepl(pattern = ".", x = tableName, fixed = TRUE)){

    # Catalogo antes do primeiro ponto
    catalogName <- sub(
      pattern = "\\..*$",
      replacement = "",
      x = tableName
    )
    # Sem catalogo, o DuckDB local
    if(catalogName == ""){
      catalogName <- "memory"
    }
    # Tabela depois do primeiro ponto
    duckdbTableName <- sub(
      pattern = "^[^.]*\\.",
      replacement = "",
      x = tableName
    )

    # Catalogo, schema main e tabela
    tableId <- Id(
      catalog = catalogName,
      schema = "main",
      table = duckdbTableName
    )

    ## Le a tabela preguicosa do dbplyr
    duckdbTable <- tbl(
      src = DuckdbConnection(),
      from = tableId
    )

    # Retorna a tabela preguicosa do dbplyr
    return(duckdbTable)
  }

  ## Nome sem ponto: tabela do Oracle. Substituto de teste da Db corporativa, que le pelo
  ## ROracle; no Docker le pelo catalogo ora e exibirTabela e ignorado
  if(is.null(schemaName)){
    schemaName <- Sys.getenv("ORACLE_DB_NAME")
  }

  # Catalogo ora, schema e tabela
  tableId <- Id(
    catalog = "ora",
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
