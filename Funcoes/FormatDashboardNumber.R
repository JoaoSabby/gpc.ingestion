FormatDashboardNumber <- function(numberValue, decimalDigits = 0L){

  ## Numero no formato brasileiro; ausente vira travessao
  formattedNumber <- formatC(
    as.numeric(numberValue), format = "f", digits = decimalDigits, big.mark = ".",
    decimal.mark = ","
  )
  formattedNumber[is.na(numberValue)] <- "—"
  formattedNumber
}
####
## Fim
#
