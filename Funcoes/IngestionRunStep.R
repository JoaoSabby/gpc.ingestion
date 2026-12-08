#' @title Executar e registrar um passo de tabela
#'
#' @usage
#' IngestionRunStep(loadStep, run, tableInfo, stepResult, afterStep = NULL)
#'
#' @description
#' Envolve todo passo de tabela: registra o início no manifesto, executa o passo e
#' registra o fim (`COMPLETE`, com as contagens do passo) ou a falha (`FAIL`, com a
#' mensagem de erro).
#'
#' @param loadStep Texto com o código do passo (`LOAD_STEP`), por exemplo
#'   `"EXTRACT_TXT"`.
#' @param run Lista devolvida por `IngestionStartRun()`, com `id` e `data_referencia`.
#' @param tableInfo Lista com `TABLE_CODE`, `TABLE_NAME`, `BATCH_NUM` e `LOAD_MODE` da
#'   tabela.
#' @param stepResult Chamada da função do passo. É avaliada dentro desta função
#'   (avaliação tardia do argumento), depois do registro de início. A função do passo
#'   devolve uma lista com `value` (valor do `tar_target`) e `manifest` (lista nomeada
#'   de colunas do manifesto a gravar).
#' @param afterStep Valor (ou lista de valores) de passos anteriores, usado só para que o
#'   `targets` execute os passos da tabela em sequência e os refaça quando o TXT
#'   extraído mudar, já que as tabelas de trabalho ficam fora do controle do `targets`.
#'   Não é lido pela função.
#'
#' @details
#' Os passos de uma tabela formam uma sequência única: um passo só começa depois que o
#' anterior terminou. Assim, o manifesto, que guarda o passo corrente da tabela, nunca
#' tem uma falha sobrescrita por outro passo da mesma tabela.
#'
#' O manifesto é único por execução e tabela; o registro de início usa `MERGE` e serve
#' tanto à primeira execução quanto à reexecução. O erro do passo é registrado e depois
#' repassado ao `targets`, que, com `error = "trim"`, deixa as demais tabelas seguirem.
#' Se o próprio registro da falha não puder ser gravado, a função emite um aviso e
#' repassa o erro original, que nunca é engolido.
#'
#' Tabela já selada (`SEAL_TABLE` em `COMPLETE`) mantém o manifesto quando um passo é
#' refeito com sucesso, como na nova extração causada pela troca do ZIP do lote: o
#' início e o fim do passo não sobrescrevem o passo, o estado nem as contagens. Uma
#' falha, ao contrário, é sempre registrada.
#'
#' Os valores do manifesto viram literais Oracle: texto entre aspas simples (com as
#' aspas internas dobradas), número sem notação científica e `NULL` para valores
#' ausentes. A mensagem de erro é limitada a 1000 caracteres, para caber em
#' `ERROR_MESSAGE` mesmo com caracteres de vários bytes.
#'
#' @section Fluxo lógico:
#' 1. Valida os argumentos.
#' 1. Grava `LOAD_STEP` e `LOAD_STATUS = 'START'` no manifesto.
#' 1. Avalia o passo. Em erro: grava `FAIL` e a mensagem e repassa o erro.
#' 1. Em sucesso: grava `COMPLETE` e as colunas do passo em uma única atualização.
#' 1. Devolve `value`.
#'
#' @section Estrutura da função:
#' `r flow_embed(
#'   flow_view(IngestionRunStep, prefix = "#", code = FALSE, narrow = TRUE),
#'   "IngestionRunStep_fluxo"
#' )`
#'
#' @section Funções chamadas:
#' `r flow_embed(
#'   flow_view_deps(
#'     IngestionRunStep, max_depth = 2, show_imports = "packages", lines = FALSE
#'   ),
#'   "IngestionRunStep_dependencias"
#' )`
#'
#' @returns O elemento `value` da lista devolvida pelo passo.
#'
#' @examples
#' \dontrun{
#' IngestionRunStep("READ_LAYOUT", run, tableInfo, IngestionReadLayout(tableInfo, pathLayout))
#' }
#'
#' @seealso \code{\link{IngestionStartRun}}
#'
#' @references
#' OpenLineage, run states. \url{https://openlineage.io/docs/spec/run-cycle/}
#'
#' Plano de produção, seção 7 (erro e reexecução).
#'
#' @importFrom cli cli_abort cli_warn
#' @export
IngestionRunStep <- function(loadStep, run, tableInfo, stepResult, afterStep = NULL) {

  # Valida o passo, a execucao e a tabela
  if (!is.character(loadStep) || length(loadStep) != 1L || !nzchar(loadStep)) {
    cli::cli_abort("{.arg loadStep} deve ser o código do passo.")
  }
  if (!is.list(run) || is.null(run$id) || is.null(run$data_referencia)) {
    cli::cli_abort("{.arg run} deve ser a execução devolvida por {.fn IngestionStartRun}.")
  }
  if (!is.list(tableInfo) || is.null(tableInfo$TABLE_CODE)) {
    cli::cli_abort("{.arg tableInfo} deve trazer {.field TABLE_CODE}.")
  }

  # Tags comuns da atualizacao do manifesto desta tabela na execucao
  manifestKey <- list(tag_run_id = run$id, tag_table_code = tableInfo$TABLE_CODE)

  # Registra o inicio do passo, criando o manifesto na primeira vez
  manifestId <- DuckdbGetQuery(TemplateRender(
    fileTemplate = "duckdb_select_UUIDV7.sql.template",
    tagsTemplate = list()
  ))$ID
  DuckdbOracleExecute(TemplateRender(
    fileTemplate = "oracle_merge_DI_LOAD_MANIFEST.sql.template",
    tagsTemplate = c(manifestKey, list(
      tag_manifest_id = manifestId,
      tag_load_mode = tableInfo$LOAD_MODE,
      tag_data_reference_date = format(run$data_referencia),
      tag_load_step = loadStep
    ))
  ))

  # Executa o passo; o erro e registrado e repassado ao targets
  stepOutput <- tryCatch(
    stepResult,
    error = function(stepError) {
      errorText <- gsub("'", "''", substr(conditionMessage(stepError), 1L, 1000L), fixed = TRUE)
      tryCatch(
        DuckdbOracleExecute(TemplateRender(
          fileTemplate = "oracle_update_DI_LOAD_MANIFEST.sql.template",
          tagsTemplate = c(manifestKey, list(
            tag_set_clause = sprintf("LOAD_STATUS = 'FAIL', ERROR_MESSAGE = '%s'", errorText),
            tag_sealed_filter = ""
          ))
        )),
        error = function(recordError) {
          cli::cli_warn("Falha ao registrar o erro de {loadStep}: {conditionMessage(recordError)}")
        }
      )
      stop(stepError)
    }
  )

  # Converte as colunas do passo em literais Oracle para a clausula SET
  manifestValues <- c(stepOutput$manifest, list(LOAD_STATUS = "COMPLETE"))
  setClause <- paste(
    vapply(
      names(manifestValues),
      function(columnName) {
        columnValue <- manifestValues[[columnName]]
        columnLiteral <- if (length(columnValue) == 0L || is.na(columnValue)) {
          "NULL"
        } else if (is.numeric(columnValue)) {
          format(columnValue, scientific = FALSE, trim = TRUE)
        } else {
          sprintf("'%s'", gsub("'", "''", as.character(columnValue), fixed = TRUE))
        }
        sprintf("%s = %s", columnName, columnLiteral)
      },
      character(1)
    ),
    collapse = ", "
  )

  # Registra o fim do passo e as contagens em uma unica atualizacao
  DuckdbOracleExecute(TemplateRender(
    fileTemplate = "oracle_update_DI_LOAD_MANIFEST.sql.template",
    tagsTemplate = c(manifestKey, list(
      tag_set_clause = setClause,
      tag_sealed_filter = "AND NOT (LOAD_STEP = 'SEAL_TABLE' AND LOAD_STATUS = 'COMPLETE')"
    ))
  ))

  stepOutput$value
}
####
## Fim
#
