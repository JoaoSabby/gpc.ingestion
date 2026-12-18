#' @title Montar os targets da fase Validation
#'
#' @usage
#' BuildPipelineValidation()
#'
#' @description
#' Monta, com `tar_plan()`, os nós da fase Validation do pipeline de uma tabela em um mês.
#'
#' @details
#' Valida o arquivo importado: aponta as linhas com erro de leitura, conversão, mês e
#' chave repetida e confere as contagens. Nós: `dataFinding`, `sourceDate`, `dataCount` e
#' `dataBatch`.
#'
#' A função não tem lógica: cada nó é escrito como `nome = Funcao(argumento = target)`,
#' e os comentários `## <Etapa>: <descricao>` dão a etapa lida pela
#' \code{\link{ReadPipelineSteps}}.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(BuildPipelineValidation, code = FALSE), "BuildPipelineValidation")`
#'
#' @return Lista de objetos de target da fase, consumida por \code{\link{BuildPipeline}}.
#'
#' @seealso \code{\link{BuildPipeline}}, \code{\link[tarchetypes]{tar_plan}}
#'
#' @references
#' The targets R Package User Manual. \url{https://books.ropensci.org/targets/}
#'
#' tarchetypes: Archetypes for Targets. \url{https://docs.ropensci.org/tarchetypes/}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' BuildPipelineValidation()
#' }
#'
#' @export
BuildPipelineValidation <- function(){

  ## Monta os targets da fase Validation
  pipelineValidation <- tar_plan(

    ## Detecting: apontamentos de leitura e conversao

    # Aponta quantidade de campos, codificacao e conversao de cada linha
    dataFinding = DetectDataFinding(
      dataType = dataType,
      columnMapping = columnMapping
    ),

    ## Checking: mes de referencia e contagens

    # Aponta as linhas com mes diferente do mes da carga
    sourceDate = CheckSourceDate(
      dataFinding = dataFinding,
      columnMapping = columnMapping
    ),
    # Confere as linhas lidas com as linhas do TXT e conta validas e rejeitadas
    dataCount = CheckDataCount(
      sourceDate = sourceDate,
      sourceLayout = sourceLayout
    ),

    ## Validating: lote importado

    # Confere o MERGE de mes anterior e aponta a chave repetida
    dataBatch = ValidateTableBatch(
      dataCount = dataCount,
      uniqueKey = uniqueKey
    )

    ## Enriching: enriquecimento pela funcao da tabela, quando existir

    # Enriquece a tabela pela EnrichTable_<TABELA>, quando existir; desligado ate a primeira tabela que precise
    # enrichedTable = EnrichTable(
    #   validatedTable = dataBatch
    # )
  )

  # Retorna a lista de targets da fase Validation para o BuildPipeline
  return(pipelineValidation)
}
####
## Fim
#
