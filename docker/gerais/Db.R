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
    # Catalogos anexados ao DuckDB
    duckdbCatalogs <- DuckdbGetQuery("SELECT database_name FROM duckdb_databases()")$database_name

    ## Catalogo anexado e tabela informada: le a tabela preguicosa do DuckDB
    if((catalogName %in% duckdbCatalogs) && (duckdbTableName != "")){

      # Catalogo, schema main e tabela
      tableId <- Id(
        catalog = catalogName,
        schema = "main",
        table = duckdbTableName
      )
      # Tabela preguicosa do dbplyr
      duckdbTable <- tbl(
        src = DuckdbConnection(),
        from = tableId
      )

      # Retorna a tabela preguicosa do dbplyr
      return(duckdbTable)
    }

    # Nome invalido para o DuckDB segue para o Oracle
    cli_warn("O nome {.val {tableName}} não aponta para uma tabela do DuckDB; a leitura segue pelo Oracle.")
  }

  ## Nome sem ponto ou invalido: tabela do Oracle. Substituto de teste da Db corporativa,
  ## que le pelo ROracle; no Docker le pelo catalogo ora e exibirTabela e ignorado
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
