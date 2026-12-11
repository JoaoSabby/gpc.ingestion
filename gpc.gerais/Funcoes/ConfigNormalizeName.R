ConfigNormalizeName <- function(configName){

  ## Aceita so texto escalar nao ausente
  if(!is_string(configName)){
    return(NA_character_)
  }

  ## Converte para snake_case sem acentos (ex.: "Data Referencia" -> "data_referencia")
  snakeName <- to_snake_case(
    string           = configName,
    transliterations = "Latin-ASCII"
  )

  ## Confere o nome convertido

  # Nome com 3 caracteres ou mais
  hasMinLength <- nchar(snakeName) >= 3L

  # Nome em snake_case iniciado por letra
  isSnakeName <- grepl("^[a-z][a-z0-9]*(_[a-z0-9]+)*$", snakeName)

  # Nome invalido devolve ausente
  if(!hasMinLength || !isSnakeName){
    return(NA_character_)
  }

  # Retorna o nome normalizado
  return(snakeName)
}
####
## Fim
#
