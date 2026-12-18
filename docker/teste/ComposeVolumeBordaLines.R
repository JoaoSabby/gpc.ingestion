# Linhas validas da TST_BORDA para o teste de volume; o VALOR_N muda a cada mes, para que o
# MERGE atualize as chaves ja carregadas e insira as novas
ComposeVolumeBordaLines <- function(dataReferencia, rowCount){

  ## Chave de cada linha
  bordaKeys <- seq_len(rowCount)

  ## Dia do mes de cada linha, de 01 a 28
  bordaDays <- stri_pad_left(
    str = bordaKeys %% 28L + 1L,
    width = 2L,
    pad = "0"
  )

  ## Linhas do TXT na ordem do layout
  bordaLines <- paste(
    bordaKeys,
    paste0(bordaKeys, ",", stri_sub(dataReferencia, 5L, 6L)),
    paste0(
      bordaDays, "/", stri_sub(dataReferencia, 5L, 6L), "/", stri_sub(dataReferencia, 1L, 4L),
      " 10:00:00.", stri_pad_left(str = bordaKeys %% 1000000L, width = 6L, pad = "0")
    ),
    paste0(stri_sub(dataReferencia, 1L, 6L), bordaDays),
    c("abcd", "éfgh")[bordaKeys %% 2L + 1L],
    paste0("T", bordaKeys %% 1000000L),
    sep = ";"
  )

  # Retorna as linhas do TXT
  return(bordaLines)
}
####
## Fim
#
