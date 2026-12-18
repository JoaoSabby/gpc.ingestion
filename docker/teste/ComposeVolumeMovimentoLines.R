# Linhas validas da TST_MOVIMENTO para o teste de volume, montadas com inteiros e texto para
# que nenhum numero saia em notacao cientifica; virgula decimal no VALOR e na MEDIDA
ComposeVolumeMovimentoLines <- function(dataReferencia, rowCount){

  ## Identificador de cada linha
  movimentoIds <- seq_len(rowCount)

  ## Dia do mes de cada linha, de 01 a 28
  movimentoDays <- stri_pad_left(
    str = movimentoIds %% 28L + 1L,
    width = 2L,
    pad = "0"
  )

  ## Fracao de seis digitos, repetida a cada milhao de linhas
  movimentoFractions <- stri_pad_left(
    str = movimentoIds %% 1000000L,
    width = 6L,
    pad = "0"
  )

  ## TAXA com ponto decimal e quatro casas
  movimentoTaxas <- paste0(
    movimentoIds %% 100000L,
    ".",
    stri_pad_left(str = movimentoIds %% 10000L, width = 4L, pad = "0")
  )

  ## MEDIDA com virgula decimal e tres casas
  movimentoMedidas <- paste0(
    movimentoIds %/% 1000L,
    ",",
    stri_pad_left(str = movimentoIds %% 1000L, width = 3L, pad = "0")
  )

  ## Linhas do TXT na ordem do layout
  movimentoLines <- paste(
    dataReferencia,
    movimentoIds,
    paste0(
      movimentoDays, "/", stri_sub(dataReferencia, 5L, 6L), "/", stri_sub(dataReferencia, 1L, 4L),
      " ", stri_pad_left(str = movimentoIds %% 24L, width = 2L, pad = "0"), ":15:30.",
      movimentoFractions
    ),
    paste0(movimentoIds, ",", movimentoFractions),
    movimentoTaxas,
    movimentoMedidas,
    c("C", "D")[movimentoIds %% 2L + 1L],
    paste("Lançamento nº", movimentoIds),
    paste0(stri_sub(dataReferencia, 1L, 6L), movimentoDays),
    sep = ";"
  )

  # Retorna as linhas do TXT
  return(movimentoLines)
}
####
## Fim
#
