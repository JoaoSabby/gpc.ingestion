#' @title Gravar a tabela conformada no dk
#'
#' @usage
#' IngestionConformTable(tableInfo, tableConstraints, rejectedRows)
#'
#' @description
#' `r lifecycle::badge("homologado")`
#'
#' Passo `CONFORM_TABLE` (fase Transformation, etapa Conforming). Grava
#' `dk.main.<TABELA>` só com as linhas sem não conformidade `ERROR`, com os tipos e a
#' ordem de colunas do Oracle, e confere R2.
#'
#' @details
#' **R2:** linhas lidas = linhas válidas + linhas rejeitadas. As três contagens vêm de
#' tabelas diferentes (stage, conformada e auditoria), o que torna a conferência
#' independente. A tabela conformada é a origem do `COPY` para o Oracle.
#'
#' Como a tabela conformada foi refeita, as contagens da carga são limpas no manifesto.
#'
#' @section Estrutura da Função:
#' `r flow_embed(flow_view(IngestionConformTable, prefix = "##", code = FALSE,
#'   narrow = TRUE), "IngestionConformTable_fluxo")`
#'
#' @section Funções Chamadas:
#' `r flow_embed(flow_view_deps(IngestionConformTable, max_depth = 2,
#'   show_imports = "packages", lines = FALSE), "IngestionConformTable_dependencias")`
#'
#' @section Ciclo de Vida:
#' Função em estágio homologado.
#'
#' @param tableInfo Lista com `TABLE_CODE`, `TABLE_NAME`, `BATCH_NUM` e `LOAD_MODE`.
#' @param tableConstraints Lista devolvida por `IngestionReadConstraints()` em `value`.
#' @param rejectedRows Número de linhas rejeitadas, devolvido por
#'   `IngestionValidateStage()`.
#'
#' @returns Lista com `value` (número de linhas válidas) e `manifest`
#'   (`VALID_ROW_COUNT` e as contagens da carga como `NULL`).
#'
#' @family Transformation
#'
#' @seealso \code{\link{IngestionValidateStage}}, \code{\link{IngestionCopyLoad}}
#'
#' @references
#' Basel Committee on Banking Supervision (2013). BCBS 239, princípio 3.
#' \url{https://www.bis.org/publ/bcbs239.pdf}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' IngestionConformTable(tableInfo, tableConstraints, 3)
#' }
#'
#' @importFrom cli cli_abort
#'
#' @export
IngestionConformTable <- function(tableInfo, tableConstraints, rejectedRows){

  ## Tags comuns das consultas da tabela
  tableTags <- list(tag_table_name = tableInfo$TABLE_NAME)

  ## Grava as linhas sem ERROR, com as colunas na ordem do Oracle
  DuckdbExecute(TemplateRender(
    fileTemplate = "duckdb_create_TABLE_CONFORMED.sql",
    tagsTemplate = c(tableTags, list(
      tag_column_names = paste(sprintf('"%s"', tableConstraints$columns$COLUMN_NAME), collapse = ", ")
    ))
  ))

  ## Contagens independentes: conformada e stage
  nValid <- as.numeric(DuckdbGetQuery(TemplateRender(
    fileTemplate = "duckdb_select_TABLE_CONFORMED_COUNT.sql", tagsTemplate = tableTags
  ))$N_VALID)
  nTotal <- as.numeric(DuckdbGetQuery(TemplateRender(
    fileTemplate = "duckdb_select_TABLE_STAGE_COUNT.sql", tagsTemplate = tableTags
  ))$N_ROWS)

  ## R2: lidas = validas + rejeitadas
  if(nTotal != nValid + rejectedRows){
    cli::cli_abort("R2: lidas ({nTotal}) diferem de válidas ({nValid}) + rejeitadas ({rejectedRows}).")
  }

  list(
    value = nValid,
    manifest = list(VALID_ROW_COUNT = nValid, INSERTED_ROW_COUNT = NA, EXISTING_ROW_COUNT = NA)
  )
}
####
## Fim
#
