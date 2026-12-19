DbHints <- function(lazyTable, hints){

  ## Valida os hints recebidos
  if(!is.character(hints) || (length(hints) == 0L) || any(is.na(hints) | (hints == ""))){
    cli_abort("{.arg hints} deve ser um texto com pelo menos um hint.", call = caller_env())
  }

  ## Envolve a consulta do dbplyr num SELECT com os hints; chamada no fim da sequencia,
  ## antes do collect, porque um verbo depois dela coloca os hints numa subconsulta

  # SQL da consulta preguicosa
  querySql <- sql_render(lazyTable)

  # Hints separados por espaco
  hintsText <- paste(
    hints,
    collapse = " "
  )

  # Consulta envolvida pelo SELECT com os hints
  hintedSql <- sql(paste0("SELECT /*+ ", hintsText, " */ * FROM (", querySql, ")"))

  # Tabela preguicosa sobre a consulta com hints, na mesma conexao
  hintedTable <- tbl(
    src = remote_con(lazyTable),
    from = hintedSql
  )

  # Retorna a tabela preguicosa com hints
  return(hintedTable)
}
####
## Fim
#
