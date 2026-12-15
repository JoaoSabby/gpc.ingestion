#' @title Ler os apontamentos de uma entrega para o Painel Ingestion
#'
#' @usage
#' ReadAuditFindings(auditManifest, tableStructure, sourceDataLayout)
#'
#' @description
#' Lê da \code{DI_INGEST_AUDIT} os apontamentos de um manifesto, com o registro bruto, e
#' acrescenta a coluna apontada, o rótulo, a explicação e a cor da regra e o teste que
#' reprovou o valor.
#'
#' @details
#' Um apontamento \code{CHECK} traz só o nome da constraint da tabela de destino; a
#' coluna vem do dicionário do Oracle (template
#' \code{oracle_select_TABLE_CHECK_COLUMNS.sql}), quando a constraint envolve uma única
#' coluna.
#'
#' O teste exibido (\code{TEST_TEXT}) segue as regras da validação:
#'
#' | Regra | Teste |
#' |---|---|
#' | \code{CHECK} | condição da constraint (\code{SEARCH_CONDITION}) |
#' | \code{NOT_NULL} | \code{COLUNA IS NOT NULL} |
#' | \code{LENGTH} | \code{LENGTH} ou \code{LENGTHB} da coluna até o tamanho do Oracle |
#' | \code{PRECISION} | \code{ABS(COLUNA) < POWER(10, p - s)} |
#' | \code{CONVERSION} | conversão para o tipo da coluna no Oracle |
#' | \code{ENCODING} | texto sem caractere de substituição (U+FFFD) |
#' | \code{FIELD_COUNT} | quantidade de campos do layout |
#' | \code{DATA_REFERENCIA} | igualdade com o mês da carga |
#' | \code{DUPLICATE_KEY} | unicidade da chave da carga |
#'
#' A estrutura da tabela e o layout vêm do store da unidade
#' (\code{tableStructure} e \code{sourceDataLayout}). As cores vêm de
#' \code{report_palette}.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(ReadAuditFindings, code = FALSE), "ReadAuditFindings")`
#'
#' @param auditManifest \code{tibble} de uma linha com o manifesto dono dos apontamentos
#'   (colunas \code{ID_DI_INGEST_MANIFEST}, \code{TABLE_NAME} e
#'   \code{DATA_REFERENCIA}).
#' @param tableStructure \code{tibble} do nó \code{tableStructure}
#'   (\code{\link{ReadTableStructureOracle}}).
#' @param sourceDataLayout \code{tibble} do nó \code{sourceDataLayout}, com uma linha
#'   por campo do layout.
#'
#' @return \code{tibble} com um apontamento por linha: \code{LINE_NUMBER},
#'   \code{RAW_RECORD}, \code{FINDING_ID}, \code{RULE}, \code{COLUMN_NAME},
#'   \code{OBSERVED_VALUE}, \code{CONSTRAINT_NAME}, \code{RULE_LABEL}, \code{RULE_HELP},
#'   \code{RULE_COLOR}, \code{CONSTRAINT_LABEL} e \code{TEST_TEXT}.
#'
#' @seealso \code{\link{CreatePanelAudit}}, \code{\link{CreatePanelAuditRecord}}
#'
#' @references
#' Oracle Database SQL Language Reference 19c: JSON_TABLE.
#' \url{https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/JSON_TABLE.html}
#'
#' ISO 8000-8:2015. Data quality: Information and data quality: Concepts and measuring.
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' auditFindings <- ReadAuditFindings(
#'   auditManifest = auditManifest,
#'   tableStructure = tableStructure,
#'   sourceDataLayout = sourceDataLayout
#' )
#' }
#'
#' @export
ReadAuditFindings <- function(auditManifest, tableStructure, sourceDataLayout){

  ## Le os apontamentos da entrega, um por linha, com o registro bruto
  auditFindings <- DuckdbOracleQueryTemplate(
    fileTemplate = "oracle_select_DI_INGEST_AUDIT_FINDINGS.sql",
    tagsTemplate = list(
      tag_manifest_id = auditManifest$ID_DI_INGEST_MANIFEST
    ),
    logger = FALSE
  ) |>
    as_tibble()

  ## Le a coluna de cada CHECK de uma unica coluna da tabela de destino
  checkColumns <- DuckdbOracleQueryTemplate(
    fileTemplate = "oracle_select_TABLE_CHECK_COLUMNS.sql",
    tagsTemplate = list(
      tag_table_name = auditManifest$TABLE_NAME
    ),
    logger = FALSE
  ) |>
    as_tibble()

  ## Define o rotulo, a explicacao e a cor de cada regra
  ruleInfo <- tibble(
    RULE = c(
      "FIELD_COUNT", "ENCODING", "CONVERSION", "DATA_REFERENCIA", "DUPLICATE_KEY",
      "NOT_NULL", "LENGTH", "PRECISION", "CHECK"
    ),
    RULE_LABEL = c(
      "Quantidade de campos", "Codificação", "Conversão de tipo", "Mês de referência",
      "Chave repetida", "Não nulo", "Tamanho máximo", "Precisão", "Domínio (CHECK)"
    ),
    RULE_HELP = c(
      "A linha não tem o número de campos do layout.",
      "O texto tem caractere inválido (erro de codificação).",
      "O valor não pôde ser convertido para o tipo do layout.",
      "O mês informado na linha é diferente do mês do arquivo.",
      "A chave da tabela aparece mais de uma vez no arquivo.",
      "Campo obrigatório veio vazio.",
      "O texto é maior que o tamanho da coluna no Oracle.",
      "O número tem mais dígitos que a precisão da coluna.",
      "O valor está fora do domínio permitido pela constraint."
    ),
    RULE_COLOR = ConfigGet("report_palette")[c(8L, 4L, 2L, 5L, 7L, 9L, 6L, 3L, 1L)]
  )

  ## Monta o tipo de cada coluna da tabela de destino, como no Oracle
  oracleColumns <- tableStructure$COLUMNS[[1L]] |>
    as_tibble() |>
    transmute(
      COLUMN_NAME,
      CHAR_USED,
      CHAR_LENGTH,
      DATA_LENGTH,
      INTEGER_DIGITS = DATA_PRECISION - DATA_SCALE,
      ORACLE_TYPE = fcase(
        DATA_TYPE == "NUMBER", paste0("NUMBER(", DATA_PRECISION, ",", DATA_SCALE, ")"),
        DATA_TYPE %in% c("VARCHAR2", "CHAR"), paste0(DATA_TYPE, "(", CHAR_LENGTH, ")"),
        default = DATA_TYPE
      )
    )

  ## Junta a coluna do CHECK, a regra e o tipo da coluna a cada apontamento
  auditFindings <- auditFindings |>
    left_join(checkColumns, by = "CONSTRAINT_NAME") |>
    mutate(COLUMN_NAME = fcoalesce(COLUMN_NAME, CHECK_COLUMN)) |>
    left_join(ruleInfo, by = "RULE") |>
    left_join(
      y = select(as_tibble(tableStructure$CHECKS[[1L]]), CONSTRAINT_NAME, SEARCH_CONDITION),
      by = "CONSTRAINT_NAME"
    ) |>
    left_join(oracleColumns, by = "COLUMN_NAME")

  ## Escreve a constraint ou o teste que reprovou cada apontamento

  # Chave da carga e quantidade de campos do layout
  uniqueKey <- str_flatten(tableStructure$UNIQUE_KEY[[1L]], collapse = ", ")
  fieldCount <- nrow(sourceDataLayout)

  # Nome da constraint do CHECK; nas demais regras, o teste e da propria ingestao
  auditFindings <- auditFindings |>
    mutate(
      CONSTRAINT_LABEL = fifelse(RULE == "CHECK", CONSTRAINT_NAME, "teste da ingestão"),
      TEST_TEXT = fcase(
        RULE == "CHECK", SEARCH_CONDITION,
        RULE == "NOT_NULL", paste0(COLUMN_NAME, " IS NOT NULL"),
        RULE == "LENGTH" & CHAR_USED == "C",
        paste0("LENGTH(", COLUMN_NAME, ") <= ", CHAR_LENGTH),
        RULE == "LENGTH", paste0("LENGTHB(", COLUMN_NAME, ") <= ", DATA_LENGTH),
        RULE == "PRECISION",
        paste0("ABS(", COLUMN_NAME, ") < POWER(10, ", INTEGER_DIGITS, ")"),
        RULE == "CONVERSION", paste0(COLUMN_NAME, " convertido para ", ORACLE_TYPE),
        RULE == "ENCODING", "texto sem caractere de substituição (U+FFFD)",
        RULE == "FIELD_COUNT", paste0("quantidade de campos = ", fieldCount, " (layout)"),
        RULE == "DATA_REFERENCIA",
        paste0("DATA_REFERENCIA = ", auditManifest$DATA_REFERENCIA),
        RULE == "DUPLICATE_KEY", paste0("chave única: ", uniqueKey),
        default = NA_character_
      )
    ) |>
    select(
      LINE_NUMBER,
      RAW_RECORD,
      FINDING_ID,
      RULE,
      COLUMN_NAME,
      OBSERVED_VALUE,
      CONSTRAINT_NAME,
      RULE_LABEL,
      RULE_HELP,
      RULE_COLOR,
      CONSTRAINT_LABEL,
      TEST_TEXT
    )

  # Retorna os apontamentos com regra, coluna e teste
  return(auditFindings)
}
####
## Fim
#
