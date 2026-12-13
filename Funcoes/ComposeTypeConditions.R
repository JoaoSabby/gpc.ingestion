ComposeTypeConditions <- function(oracleColumns){

  ## Monta as referencias as colunas da view tipada

  # Texto de origem
  sourceColumns <- paste0('"', oracleColumns$COLUMN_NAME, '__SOURCE"')

  # Valor tipado
  typedColumns <- paste0('"', oracleColumns$COLUMN_NAME, '"')

  # Divisor em microssegundos da precisao do TIMESTAMP(0 a 5); 1 para DATE e precisao 6
  fractionDivisor <- fifelse(
    oracleColumns$DATA_TYPE != "DATE" & oracleColumns$TIME_PRECISION %in% 0:5,
    as.integer(10^(6L - oracleColumns$TIME_PRECISION)),
    1L
  )

  ## Monta a condicao de violacao de tipo de cada coluna

  # Data fora do intervalo do Oracle ou com fracao alem da precisao (o TIMESTAMP tambem
  # com mais de seis digitos), numero sem precisao declarada com escala acima do limite,
  # ou valor preenchido que nao converte
  typeConditions <- fcase(
    oracleColumns$TYPE_FAMILY == "DATETIME",
    paste0(
      sourceColumns, " IS NOT NULL AND (", typedColumns, " IS NULL OR CASE WHEN ",
      typedColumns, " BETWEEN TIMESTAMP '0001-01-01 00:00:00' AND ",
      "TIMESTAMP '9999-12-31 23:59:59.999999' THEN epoch_us(", typedColumns, ") % ",
      fractionDivisor, " <> 0 ELSE TRUE END",
      fifelse(
        oracleColumns$DATA_TYPE != "DATE",
        paste0(" OR regexp_matches(", sourceColumns, ", ':[0-9]{2}[.,][0-9]{6}0*[1-9]')"),
        ""
      ),
      ")"
    ),
    !is.na(oracleColumns$MAX_SCALE),
    paste0(
      sourceColumns, " IS NOT NULL AND (", typedColumns, " IS NULL OR NOT regexp_full_match(",
      sourceColumns, ", '[+-]?[0-9]*([.,][0-9]{0,", oracleColumns$MAX_SCALE, "}0*)?'))"
    ),
    default = paste0(sourceColumns, " IS NOT NULL AND ", typedColumns, " IS NULL")
  )

  # Retorna uma condicao por coluna
  return(typeConditions)
}
####
## Fim
#
