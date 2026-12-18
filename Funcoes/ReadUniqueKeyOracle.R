ReadUniqueKeyOracle <- function(tableName, logger = TRUE){

  ## Le as colunas dos indices UNIQUE validos da tabela no dicionario do Oracle

  # Indices UNIQUE validos da tabela
  uniqueIndexes <- Db(
    tableName = "USER_INDEXES",
    schemaName = "SYS",
    driverOracle = "duckdb_oraduck",
    exibirTabela = FALSE
  ) |>
    filter(
      TABLE_NAME == !!tableName,
      UNIQUENESS == "UNIQUE",
      INDEX_TYPE == "NORMAL",
      STATUS %in% c("VALID", "N/A")
    ) |>
    select(INDEX_NAME)

  # Colunas dos indices, na ordem de cada indice
  keyColumns <- Db(
    tableName = "USER_IND_COLUMNS",
    schemaName = "SYS",
    driverOracle = "duckdb_oraduck",
    exibirTabela = FALSE
  ) |>
    filter(TABLE_NAME == !!tableName) |>
    select(
      INDEX_NAME,
      COLUMN_NAME,
      POSITION = COLUMN_POSITION
    ) |>
    inner_join(
      y = uniqueIndexes,
      by = "INDEX_NAME"
    ) |>
    DbCollect(logger = logger) |>
    mutate(POSITION = as.integer(POSITION)) |>
    arrange(
      INDEX_NAME,
      POSITION
    )

  ## Marca a chave da carga: o indice que nao e so a coluna surrogate ID_, senao o primeiro

  # Indices em ordem de escolha: os de coluna unica ID_ por ultimo, depois pelo nome
  indexOrder <- keyColumns |>
    group_by(INDEX_NAME) |>
    summarise(IS_SURROGATE = (n() == 1L & all(str_starts(COLUMN_NAME, "ID_")))) |>
    arrange(
      IS_SURROGATE,
      INDEX_NAME
    )

  # Colunas com a marca da chave escolhida
  keyColumns <- keyColumns |>
    mutate(IS_UNIQUE_KEY = as.integer(INDEX_NAME == indexOrder$INDEX_NAME[1L]))

  # Retorna as colunas dos indices UNIQUE com a marca da chave da carga
  return(keyColumns)
}
####
## Fim
#
