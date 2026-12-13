ComposeTestLayout <- function(layoutColumns, txtLines, dataReferencia){

  ## Monta as linhas de coluna em largura fixa, como no layout da extracao

  # Cabecalho e uma linha por coluna: POSICAO CODIGO CAMPO TIPO TAM DEC FORMATO
  columnLines <- c(
    paste0("POSICAO CODIGO ", str_pad("CAMPO", 50L, side = "right"),
      "TIPO      TAM  DEC FORMATO"),
    paste0(
      " ", str_pad(seq_len(nrow(layoutColumns)), 5L, pad = "0"),
      "  ", str_pad(seq_len(nrow(layoutColumns)) + 100L, 5L, pad = "0"),
      "  ", str_pad(layoutColumns$CAMPO, 50L, side = "right"),
      str_pad(layoutColumns$TIPO, 10L, side = "right"),
      str_pad(layoutColumns$TAM, 4L, pad = "0"),
      " ", str_pad(layoutColumns$DEC, 3L, pad = "0"),
      " ", layoutColumns$FORMATO
    )
  )

  ## Monta o rodape, com o total de registros e ponto como separador de milhar
  footerLines <- c(
    "",
    "INFORMAÇÕES DA EXTRAÇÃO DO(S) ARQUIVO(S):",
    paste0("PARAM1: ", dataReferencia),
    "ARQUIVO DELIMITADO POR ;",
    "DELIMITADOR DE TEXTO: NENHUM",
    "SEPARADOR DECIMAL: VÍRGULA",
    "NOME DOS CAMPOS NA 1ª LINHA: NÃO",
    paste0(
      "QTD TOTAL DE REGISTROS: ",
      prettyNum(length(txtLines), big.mark = ".", decimal.mark = ",")
    )
  )

  # Layout em Latin-1, como o arquivo da extracao
  layoutLines <- iconv(c(trimws(columnLines, "right"), footerLines), "UTF-8", "latin1")

  # Retorna as linhas do layout
  return(layoutLines)
}
####
## Fim
#
