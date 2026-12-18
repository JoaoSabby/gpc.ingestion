#' @title Montar os targets da fase Acquisition
#'
#' @usage
#' BuildPipelineAcquisition()
#'
#' @description
#' Monta, com `tar_plan()`, os nós da fase Acquisition do pipeline de uma tabela em um mês.
#'
#' @details
#' Obtém os arquivos da entrega: confere o hash do ZIP, extrai o TXT e o layout e lê o
#' layout. Nós: `sourceZipHash`, `sourceDataFile`, `sourceLayoutFile` e `sourceLayout`.
#'
#' A função não tem lógica: cada nó é escrito como `nome = Funcao(argumento = target)`,
#' e os comentários `## <Etapa>: <descricao>` dão a etapa lida pela
#' \code{\link{ReadPipelineSteps}}.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(BuildPipelineAcquisition, code = FALSE), "BuildPipelineAcquisition")`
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
#' BuildPipelineAcquisition()
#' }
#'
#' @export
BuildPipelineAcquisition <- function(){

  ## Monta os targets da fase Acquisition
  pipelineAcquisition <- tar_plan(

    ## Hashing: ZIP ja concluido em outro mes

    # Calcula o SHA-256 do ZIP e confere o ZIP ja concluido
    sourceZipHash = CheckSourceZipHash(
      ingestManifest = ingestManifest
    ),

    ## Extracting: TXT e layout do ZIP

    # Extrai o TXT, registra a origem no manifesto (EXTRACTED) e conclui o MERGE de arquivo igual
    sourceDataFile = ExtractSourceDataFile(
      sourceZipHash = sourceZipHash
    ),
    # Extrai o layout do TXT
    sourceLayoutFile = ExtractSourceLayoutFile(
      sourceDataFile = sourceDataFile
    ),

    ## Reading: layout do arquivo

    # Le o layout: nome, tipo, tamanho, decimais e formato de cada campo
    sourceLayout = LoadSourceLayout(
      sourceLayoutFile = sourceLayoutFile
    )
  )

  # Retorna a lista de targets da fase Acquisition para o BuildPipeline
  return(pipelineAcquisition)
}
####
## Fim
#
