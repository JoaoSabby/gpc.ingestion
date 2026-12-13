ComposeTypeConditions <- function(oracleColumns){

  ## Monta as referencias as colunas da view tipada

  # Texto de origem
  sourceColumns <- paste0('"', oracleColumns$COLUMN_NAME, '__SOURCE"')

  # Valor tipado
  typedColumns <- paste0('"', oracleColumns$COLUMN_NAME, '"')

  ## Monta a condicao de violacao de tipo de cada coluna

  # Valor preenchido que nao converte; data fora do intervalo do Oracle; TIMESTAMP(6) com
  # fracao de segundo alem de seis digitos; numero com mais casas decimais que a escala
  typeConditions <- fcase(
    oracleColumns$TYPE_FAMILY == "DATETIME",
    paste0(
      sourceColumns, " IS NOT NULL AND (", typedColumns, " IS NULL OR ", typedColumns,
      " NOT BETWEEN TIMESTAMP '0001-01-01 00:00:00' AND TIMESTAMP '9999-12-31 23:59:59.999999'",
      fifelse(
        oracleColumns$DATA_TYPE == "DATE",
        "",
        paste0(" OR regexp_matches(", sourceColumns, ", ':[0-9]{2}[.,][0-9]{6}0*[1-9]')")
      ),
      ")"
    ),
    default = paste0(
      sourceColumns, " IS NOT NULL AND (", typedColumns, " IS NULL OR NOT regexp_full_match(",
      sourceColumns, ", '[+-]?[0-9]*([.,][0-9]{0,", oracleColumns$DATA_SCALE, "}0*)?'))"
    )
  )

  # Retorna uma condicao por coluna
  return(typeConditions)
}
####
## Fim
#
