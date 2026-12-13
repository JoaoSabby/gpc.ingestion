ComposeLengthConditions <- function(oracleColumns){

  ## Monta a condicao de violacao de tamanho de cada coluna

  # Texto de origem na view tipada
  sourceColumns <- paste0('"', oracleColumns$COLUMN_NAME, '__SOURCE"')

  # Tamanho em caracteres (C) ou bytes (B) e, em VARCHAR2 e CHAR de caractere num banco
  # AL32UTF8, tambem o teto em bytes, onde o UTF-8 do motor coincide com o do Oracle
  lengthConditions <- paste0(
    fifelse(oracleColumns$CHAR_USED %in% "B", "strlen(", "length("),
    sourceColumns, ") > ", oracleColumns$CHAR_LENGTH,
    fifelse(
      oracleColumns$CHAR_USED %in% "C" &
        oracleColumns$DATA_TYPE %in% c("VARCHAR2", "CHAR") &
        oracleColumns$CHARACTER_SET %in% "AL32UTF8",
      paste0(" OR strlen(", sourceColumns, ") > ", oracleColumns$DATA_LENGTH),
      ""
    )
  )

  # Retorna uma condicao por coluna
  return(lengthConditions)
}
####
## Fim
#
