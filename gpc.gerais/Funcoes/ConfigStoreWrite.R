ConfigStoreWrite <- function(configKey, configValue, configNamespace){

  ## Identifica a coluna do valor

  # Colunas de lista, uma por classe primitiva, e a coluna binaria
  valueColumns <- tibble(
    VALUE_CLASS = c("numeric", "integer", "logical", "character", "raw"),
    TEMPLATE_TAG = c(
      "tag_double_value",
      "tag_integer_value",
      "tag_logical_value",
      "tag_character_value",
      "tag_raw_value"
    )
  )

  # Vetor sem atributos de uma das classes primitivas vai, como lista, na coluna da classe
  isPrimitive <- is.atomic(configValue) &&
    is.null(attributes(configValue)) &&
    class(configValue)[[1L]] %in% valueColumns$VALUE_CLASS[1:4]

  # Qualquer outro objeto (lista, data, fator, nomes, binario) vai serializado
  valueClass <- "raw"
  if(isPrimitive){
    valueClass <- class(configValue)[[1L]]
  }

  ## Monta o literal SQL do valor

  # Objeto serializado em hexadecimal
  valueLiteral <- paste0(
    "unhex('",
    str_flatten(as.character(serialize(configValue, NULL))),
    "')"
  )

  # Vetor primitivo como lista SQL; o template converte para o tipo da coluna
  if(isPrimitive){

    # Texto de cada elemento; double em 17 digitos para nao perder precisao
    valueText <- as.character(configValue)
    if(valueClass == "numeric"){
      valueText <- map_chr(
        .x = configValue,
        .f = deparse,
        control = "digits17"
      )
    }

    # Elemento entre aspas, com aspas simples escapadas
    valueText <- paste0(
      "'",
      str_replace_all(valueText, fixed("'"), "''"),
      "'",
      recycle0 = TRUE
    )

    # Elemento ausente vira NULL
    isMissing <- is.na(configValue)

    # NaN do double continua NaN
    if(valueClass == "numeric"){
      isMissing <- isMissing & !is.nan(configValue)
    }

    # Substitui os ausentes
    valueText[isMissing] <- "NULL"

    # Lista SQL com todos os elementos
    valueLiteral <- paste0("[", str_flatten(valueText, collapse = ", "), "]")
  }

  # Literal em uma coluna e NULL nas demais
  valueLiterals <- rep("NULL", nrow(valueColumns))
  valueLiterals[valueColumns$VALUE_CLASS == valueClass] <- valueLiteral

  ## Grava ou substitui a chave

  # Garante a tabela da configuracao
  DuckdbExecute(TemplateRead(fileTemplate = "duckdb_create_CONFIG_STORE.sql"))

  # Grava a chave com o valor na coluna da classe
  DuckdbExecute(TemplateRender(
    fileTemplate = "duckdb_insert_CONFIG_STORE.sql",
    tagsTemplate = c(
      list(
        tag_config_namespace = configNamespace,
        tag_config_key       = configKey
      ),
      set_names(as.list(valueLiterals), valueColumns$TEMPLATE_TAG)
    )
  ))

  # Retorna o valor gravado
  return(invisible(configValue))
}
####
## Fim
#
