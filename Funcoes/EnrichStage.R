EnrichStage <- function(conformedStage, tableConstraints){

  ## Localiza a funcao de enriquecimento propria da tabela

  # Nome da funcao de enriquecimento da tabela
  enrichFunction <- paste0("EnrichStage_", conformedStage$TABLE_NAME)

  # Sem funcao de enriquecimento, o stage segue como esta
  if(!exists(enrichFunction, mode = "function")){
    return(conformedStage)
  }

  ## Aplica o enriquecimento, que devolve o stage com a nova tabela
  enrichedStage <- exec(
    enrichFunction,
    conformedStage   = conformedStage,
    tableConstraints = tableConstraints
  )

  ## Confere que o enriquecimento nao mudou a quantidade de linhas

  # Tabela enriquecida no catalogo qk
  enrichedTable <- tbl(DuckdbConnection(), I(paste0("qk.main.", enrichedStage$STAGE_TABLE)))

  # Linhas da tabela enriquecida
  enrichedRows <- enrichedTable |>
    count() |>
    pull(n) |>
    as.numeric()

  # Enriquecimento com a mesma quantidade de linhas validas
  hasSameRows <- enrichedRows == conformedStage$MANIFEST$VALID_ROW_COUNT

  # Interrompe quando o enriquecimento mudou a quantidade de linhas
  if(!hasSameRows){
    cli_abort("{.fn {enrichFunction}} mudou a quantidade de linhas: {enrichedRows}.")
  }

  ## Confere NOT NULL e tamanho maximo do Oracle nas colunas preenchidas

  # Colunas da tabela de destino
  oracleColumns <- tableConstraints$columns

  # Colunas NOT NULL
  requiredColumns <- oracleColumns$COLUMN_NAME[oracleColumns$NULLABLE == "N"]

  # Colunas de texto
  isText <- oracleColumns$TYPE_FAMILY == "TEXT"

  # Condicoes de violacao: coluna obrigatoria nula ou texto acima do tamanho
  violationConditions <- c(
    paste0('"', requiredColumns, '" IS NULL', recycle0 = TRUE),
    paste0(
      'length(CAST("', oracleColumns$COLUMN_NAME[isText], '" AS VARCHAR)) > ',
      as.integer(oracleColumns$CHAR_LENGTH[isText]),
      recycle0 = TRUE
    )
  )

  # Linhas que violam alguma condicao; sem condicoes, nenhuma
  violationCount <- 0

  # Com condicoes, conta as linhas que violam ao menos uma
  if(length(violationConditions) > 0L){
    violationCount <- enrichedTable |>
      filter(sql(str_flatten(violationConditions, collapse = " OR "))) |>
      count() |>
      pull(n) |>
      as.numeric()
  }

  # Interrompe quando o enriquecimento gerou linhas fora das restricoes
  if(violationCount > 0){
    cli_abort(
      "{.fn {enrichFunction}} gerou {violationCount} linhas fora das restrições da tabela."
    )
  }

  # Retorna o stage enriquecido
  return(enrichedStage)
}
####
## Fim
#
