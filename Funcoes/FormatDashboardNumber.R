FormatDashboardNumber <- function(numberValue, decimalDigits = 0L){

  ## Converte para o formato brasileiro
  formattedNumber <- formatC(
    x            = as.numeric(numberValue),
    format       = "f",
    digits       = decimalDigits,
    big.mark     = ".",
    decimal.mark = ","
  )

  # Valor ausente vira travessao
  formattedNumber[is.na(numberValue)] <- "—"

  # Retorna os numeros como texto
  return(formattedNumber)
}
####
## Fim
#
