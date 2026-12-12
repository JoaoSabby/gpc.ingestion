FormatDashboardTime <- function(timeValue){

  ## Converte para texto ISO 8601 no fuso local (AAAA-MM-DDTHH:MM:SS)
  isoTime <- format_ISO8601(timeValue)

  ## Reordena para o formato brasileiro DD/MM/AAAA HH:MM
  formattedTime <- paste0(
    str_sub(isoTime, 9L, 10L), "/",
    str_sub(isoTime, 6L, 7L), "/",
    str_sub(isoTime, 1L, 4L), " ",
    str_sub(isoTime, 12L, 16L)
  )

  # Retorna o instante como texto
  return(formattedTime)
}
####
## Fim
#
