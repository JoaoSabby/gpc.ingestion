#' @title Montar a tabela campo-valor de um manifesto
#'
#' @usage
#' CreatePanelManifestTable(manifestRow)
#'
#' @description
#' Monta a tabela de duas colunas (Campo e Valor) com os campos de um manifesto da
#' \code{DI_INGEST_MANIFEST}, rotulados em português.
#'
#' @details
#' Números saem com separador de milhar brasileiro; a fase sai com o rótulo e o código
#' (por exemplo, "Concluída (CONCLUDED)"); valor ausente vira travessão. Arquivos,
#' hash e identificadores saem em fonte monoespaçada. A tabela tem \code{thead}, que o
#' cabeçalho fixo do Quarto exige.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(CreatePanelManifestTable, code = FALSE), "CreatePanelManifestTable")`
#'
#' @param manifestRow \code{tibble} de uma linha, de \code{\link{ReadIngestManifests}}.
#'
#' @return Objeto \code{htmltools} com a tabela campo-valor.
#'
#' @seealso \code{\link{CreatePanelManifest}}
#'
#' @references
#' ISO/IEC 11179-3:2023. Information technology: Metadata registries (MDR), Part 3.
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' manifestTable <- CreatePanelManifestTable(shownManifest)
#' }
#'
#' @export
CreatePanelManifestTable <- function(manifestRow){

  ## Define o rotulo de cada campo exibido, na ordem da tabela
  manifestFields <- c(
    TABLE_NAME = "Tabela",
    TABLE_CODE = "Código",
    DATA_REFERENCIA = "Mês de referência",
    LOAD_MODE = "Modo de carga",
    INGEST_PHASE = "Fase",
    SOURCE_KIND = "Origem",
    RUN_REASON = "Motivo",
    REASON_TEXT = "Justificativa",
    SOURCE_ZIP = "Arquivo ZIP",
    SOURCE_FILE = "Arquivo TXT",
    FILE_SHA256 = "SHA-256 do TXT",
    FILE_SIZE_BYTES = "Tamanho (bytes)",
    TOTAL_ROW_COUNT = "Linhas lidas",
    VALID_ROW_COUNT = "Linhas válidas",
    REJECTED_ROW_COUNT = "Linhas rejeitadas",
    LOADED_ROW_COUNT = "Linhas carregadas",
    ID_DI_INGEST_MANIFEST = "ID do manifesto",
    ID_DI_INGEST_RUN = "ID da execução",
    ID_DI_INGEST_MANIFEST_ORIGINAL = "ID do manifesto original",
    CREATED_AT = "Registrado em (UTC)"
  )

  # Campos em fonte monoespacada
  monoFields <- c(
    "SOURCE_ZIP", "SOURCE_FILE", "FILE_SHA256", "ID_DI_INGEST_MANIFEST", "ID_DI_INGEST_RUN",
    "ID_DI_INGEST_MANIFEST_ORIGINAL"
  )

  # Rotulo de cada fase
  phaseLabels <- c(
    CONCLUDED = "Concluída",
    LOADED = "Carregada",
    VALIDATED = "Validada",
    EXTRACTED = "Extraída"
  )

  ## Monta uma linha campo-valor por campo do manifesto
  fieldRows <- map(
    .x = names(manifestFields),
    .f = function(fieldName){

      # Valor do campo
      fieldValue <- manifestRow[[fieldName]]

      # Numero no formato brasileiro
      if(is.numeric(fieldValue)){
        fieldValue <- FormatDashboardNumber(fieldValue)
      }

      # Fase com rotulo e codigo
      if(fieldName == "INGEST_PHASE"){
        fieldValue <- paste0(phaseLabels[[fieldValue]], " (", fieldValue, ")")
      }

      # Valor ausente vira travessao
      if(is.na(fieldValue) || (fieldValue == "")){
        fieldValue <- "—"
      }

      # Classe da celula do valor
      valueClass <- NULL
      if(fieldName %in% monoFields){
        valueClass <- "gi-mono"
      }

      # Linha campo-valor
      tags$tr(tags$th(manifestFields[[fieldName]]), tags$td(class = valueClass, fieldValue))
    }
  )

  ## Monta a tabela campo-valor
  manifestTable <- tags$table(
    class = "gi-kv",
    tags$thead(tags$tr(tags$th("Campo"), tags$th("Valor"))),
    tags$tbody(fieldRows)
  )

  # Retorna a tabela campo-valor
  return(manifestTable)
}
####
## Fim
#
