EnrichStage <- function(conformedStage, tableConstraints, ingestionContext){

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
    conformedStage = conformedStage,
    tableConstraints = tableConstraints,
    ingestionContext = ingestionContext
  )

  ## Confere que o enriquecimento nao mudou a quantidade de linhas

  # Tabela enriquecida no catalogo qk
  enrichedTable <- tbl(DuckdbConnection(), I(paste0("qk.main.", enrichedStage$STAGE_TABLE)))

  # Linhas da tabela enriquecida
  nEnriched <- enrichedTable |>
    count() |>
    pull(n) |>
    as.numeric()

  # Interrompe quando o enriquecimento mudou a quantidade de linhas
  if(nEnriched != conformedStage$MANIFEST$VALID_ROW_COUNT){
    cli_abort("{.fn {enrichFunction}} mudou a quantidade de linhas: {nEnriched}.")
  }

  ## Confere NOT NULL e tamanho maximo do Oracle nas colunas preenchidas

  # Colunas da tabela de destino
  oracleColumns <- tableConstraints$columns

  # Colunas NOT NULL e colunas de texto
  requiredColumns <- oracleColumns$COLUMN_NAME[oracleColumns$NULLABLE == "N"]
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
  nViolation <- 0
  if(length(violationConditions) > 0L){
    nViolation <- enrichedTable |>
      filter(sql(str_flatten(violationConditions, collapse = " OR "))) |>
      count() |>
      pull(n) |>
      as.numeric()
  }

  # Interrompe quando o enriquecimento gerou linhas fora das restricoes
  if(nViolation > 0){
    cli_abort("{.fn {enrichFunction}} gerou {nViolation} linhas fora das restricoes da tabela.")
  }

  # Retorna o stage enriquecido
  return(enrichedStage)
}
####
## Fim
#
