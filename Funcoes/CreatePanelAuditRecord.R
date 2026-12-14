#' @title Montar o detalhe de um registro rejeitado no Painel Ingestion
#'
#' @usage
#' CreatePanelAuditRecord(lineFindings, layoutNames)
#'
#' @description
#' Monta o detalhe que abre sob um registro rejeitado: o registro bruto com os campos
#' apontados marcados e uma tabela com coluna, regra, valor observado e a constraint ou
#' o teste de cada apontamento.
#'
#' @details
#' O registro bruto é separado por \code{;} e cada campo recebe, pela posição, o nome do
#' layout; o campo cuja coluna foi apontada fica marcado em vermelho, com o nome da
#' coluna embaixo. Campo além do layout fica sem nome. Quando o apontamento não traz o
#' valor observado (caso do \code{CHECK} validado no Oracle), o valor vem do próprio
#' registro bruto.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(CreatePanelAuditRecord, code = FALSE), "CreatePanelAuditRecord")`
#'
#' @param lineFindings \code{tibble} com os apontamentos de uma linha, de
#'   \code{\link{ReadAuditFindings}}.
#' @param layoutNames Vetor de texto com os nomes dos campos do layout, na ordem do
#'   arquivo.
#'
#' @return Objeto \code{htmltools} com o detalhe do registro.
#'
#' @seealso \code{\link{CreatePanelAudit}}
#'
#' @references
#' RFC 4180. Common Format and MIME Type for Comma-Separated Values (CSV) Files.
#' \url{https://www.rfc-editor.org/rfc/rfc4180}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' recordDetail <- CreatePanelAuditRecord(
#'   lineFindings = lineFindings,
#'   layoutNames = sourceDataLayout$COLUMN_NAME
#' )
#' }
#'
#' @export
CreatePanelAuditRecord <- function(lineFindings, layoutNames){

  ## Separa o registro bruto em campos, com o nome do layout pela posicao

  # Numero da linha e registro bruto
  lineNumber <- first(lineFindings$LINE_NUMBER)
  rawRecord <- first(lineFindings$RAW_RECORD)

  # Valores dos campos, separados por ponto e virgula
  fieldValues <- str_split_1(rawRecord, ";")

  # Nome de cada campo; campo alem do layout fica sem nome
  fieldNames <- c(layoutNames, rep(NA_character_, length(fieldValues)))[seq_along(fieldValues)]

  ## Marca no registro bruto os campos apontados, com o nome da coluna embaixo

  # Cada campo, marcado quando a coluna foi apontada
  rawFields <- map2(
    .x = fieldNames,
    .y = fieldValues,
    .f = function(fieldName, fieldValue){

      # Campo sem apontamento
      if(!isTRUE(fieldName %in% lineFindings$COLUMN_NAME)){
        return(span(class = "gi-raw-field", title = fieldName, fieldValue))
      }

      # Campo vazio aparece como conjunto vazio, para a marca ficar visivel
      shownValue <- fieldValue
      if(fieldValue == ""){
        shownValue <- "∅"
      }

      # Campo apontado
      tags$mark(class = "gi-raw-bad", `data-col` = fieldName, title = fieldName, shownValue)
    }
  )

  # Campos intercalados com o separador original
  rawLine <- map(
    .x = seq_along(rawFields),
    .f = function(fieldIndex){
      list(
        if(fieldIndex > 1L) span(class = "gi-raw-sep", ";"),
        rawFields[[fieldIndex]]
      )
    }
  )

  ## Monta uma linha da tabela por apontamento, com a constraint ou o teste
  findingRows <- map(
    .x = seq_len(nrow(lineFindings)),
    .f = function(findingIndex){

      # Apontamento
      findingRow <- lineFindings[findingIndex, ]

      # Valor observado; sem ele, o valor do campo no registro bruto
      observedValue <- fcoalesce(
        findingRow$OBSERVED_VALUE,
        fieldValues[fmatch(findingRow$COLUMN_NAME, fieldNames)],
        "—"
      )

      # Linha com coluna, regra, valor e constraint ou teste
      tags$tr(
        tags$td(class = "gi-mono", fcoalesce(findingRow$COLUMN_NAME, "Linha inteira")),
        tags$td(
          span(
            class = "gi-rule-chip",
            style = paste0("background:", findingRow$RULE_COLOR),
            findingRow$RULE_LABEL
          )
        ),
        tags$td(class = "gi-mono", observedValue),
        tags$td(
          div(class = "gi-test-name", findingRow$CONSTRAINT_LABEL),
          div(class = "gi-test-code", fcoalesce(findingRow$TEST_TEXT, "—"))
        )
      )
    }
  )

  ## Monta o detalhe com o registro bruto marcado e a tabela de apontamentos
  recordDetail <- div(
    class = "gi-detail",
    tags$h6(paste("Registro bruto da linha", lineNumber)),
    div(class = "gi-raw", rawLine),
    tags$h6("Apontamentos"),
    tags$table(
      class = "gi-kv gi-findings",
      tags$thead(
        tags$tr(
          tags$th("Coluna"),
          tags$th("Regra"),
          tags$th("Valor observado"),
          tags$th("Constraint ou teste")
        )
      ),
      tags$tbody(findingRows)
    )
  )

  # Retorna o detalhe do registro
  return(recordDetail)
}
####
## Fim
#
