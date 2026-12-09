#' @title Higienizar e padronizar o stage
#'
#' @usage
#' IngestionCleanseStage(tableInfo, layoutColumns, stageRows)
#'
#' @description
#' `r lifecycle::badge("homologado")`
#'
#' Passo `CLEANSE_STAGE` (fase Transformation, etapa Cleansing). Grava
#' `dk.main.<TABELA>_CLEAN` com cada campo do layout higienizado, ainda em `VARCHAR`.
#'
#' @details
#' Em cada campo: remove caracteres de controle (`[[:cntrl:]]`), apara espaços nas pontas
#' e converte texto vazio em `NULL`. Nenhum valor é convertido de tipo nesta etapa.
#'
#' @section Estrutura da Função:
#' `r flow_embed(flow_view(IngestionCleanseStage, prefix = "##", code = FALSE,
#'   narrow = TRUE), "IngestionCleanseStage_fluxo")`
#'
#' @section Funções Chamadas:
#' `r flow_embed(flow_view_deps(IngestionCleanseStage, max_depth = 2,
#'   show_imports = "packages", lines = FALSE), "IngestionCleanseStage_dependencias")`
#'
#' @section Ciclo de Vida:
#' Função em estágio homologado.
#'
#' @param tableInfo Lista com `TABLE_CODE`, `TABLE_NAME`, `BATCH_NUM` e `LOAD_MODE`.
#' @param layoutColumns Vetor de caracteres com os nomes das colunas do layout.
#' @param stageRows Número de linhas do stage, devolvido por `IngestionStageTxt()`; liga
#'   este passo ao anterior no pipeline e é devolvido sem alteração.
#'
#' @returns Lista com `value` (`stageRows`) e `manifest` vazio.
#'
#' @family Transformation
#'
#' @seealso \code{\link{IngestionStageTxt}}, \code{\link{IngestionValidateStage}}
#'
#' @references
#' Kimball, R. e Caserta, J. (2004). The Data Warehouse ETL Toolkit. Wiley (data
#' cleansing system).
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' IngestionCleanseStage(tableInfo, c("COD", "NOME"), 1000)
#' }
#'
#' @export
IngestionCleanseStage <- function(tableInfo, layoutColumns, stageRows){

  ## Remove controles, apara espacos e transforma texto vazio em NULL; usa CASE em vez de
  ## NULLIF porque o quack nao envia NULLIF ao servidor e recusa o CTAS entre tabelas do dk
  cleanExpressions <- sprintf(
    paste0(
      "CASE WHEN trim(regexp_replace(\"%1$s\", '[[:cntrl:]]', '', 'g')) = '' THEN NULL ",
      "ELSE trim(regexp_replace(\"%1$s\", '[[:cntrl:]]', '', 'g')) END AS \"%1$s\""
    ),
    layoutColumns
  )

  ## Grava a tabela higienizada
  DuckdbExecute(TemplateRender(
    fileTemplate = "duckdb_create_TABLE_CLEAN.sql",
    tagsTemplate = list(
      tag_table_name = tableInfo$TABLE_NAME,
      tag_column_expressions = paste(cleanExpressions, collapse = ",\n  ")
    )
  ))

  list(value = stageRows, manifest = list())
}
####
## Fim
#
