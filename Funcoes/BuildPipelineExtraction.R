#' @title Montar os targets da fase Extraction
#'
#' @usage
#' BuildPipelineExtraction()
#'
#' @description
#' Monta, com `tar_plan()`, os nós da fase Extraction do pipeline de uma tabela em um
#' mês.
#'
#' @details
#' Cria o schema de trabalho (`workSchema`), extrai do ZIP o TXT de dados e o layout
#' (`sourceDataFile`, `sourceLayoutFile`), registra a entrega no manifesto
#' (`ingestManifest`), lê o layout e a estrutura da tabela de destino
#' (`sourceDataLayout`, `tableStructure`) e carrega a tabela tipada (`sourceTable`).
#'
#' A função não tem lógica: cada nó é escrito como `nome = Funcao(argumento = target)`,
#' e os comentários `## <Etapa>:` do plano dão a etapa gravada no log do pipeline por
#' \code{\link{LoggerPipelineStart}}.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(BuildPipelineExtraction, code = FALSE), "BuildPipelineExtraction")`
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
#' BuildPipelineExtraction()
#' }
#'
#' @export
BuildPipelineExtraction <- function(){

  ## Monta os targets da fase Extraction
  pipelineExtraction <- tar_plan(

    ## Setting up: schema de trabalho criado depois da Verification

    # Cria o schema dk.INGESTION e devolve a descricao da carga com o hash do ZIP
    workSchema = CreateWorkSchema(
      sourceZip = sourceZip,
      sourceZipHash = sourceZipHash,
      targetTable = targetTable
    ),

    ## Extracting: arquivos da tabela extraidos do ZIP

    # Extrai do ZIP o arquivo de dados da tabela e devolve sua descricao
    sourceDataFile = ExtractSourceDataFile(
      workSchema = workSchema
    ),

    ## Registering: entrega registrada no manifesto

    # Grava o manifesto em EXTRACTED; no MERGE com o arquivo da ultima entrega, conclui e
    # encerra o pipeline
    ingestManifest = CreateManifest(
      workSchema = workSchema,
      sourceDataFile = sourceDataFile
    ),

    ## Loading: layout extraido e lido, estrutura de destino lida e TXT carregado na tabela
    ## tipada

    # Extrai do ZIP o arquivo de layout da tabela, depois do manifesto, e devolve seu caminho
    sourceLayoutFile = ExtractSourceLayoutFile(
      ingestManifest = ingestManifest
    ),
    # Le chave, colunas, data types e CHECKs da tabela de destino
    tableStructure = ReadTableStructureOracle(
      targetTable = targetTable
    ),
    # Le o layout e devolve as colunas do arquivo de dados com tipo e formato
    sourceDataLayout = LoadSourceDataLayout(
      sourceLayoutFile = sourceLayoutFile
    ),
    # Carrega o TXT na tabela tipada, com o registro bruto e os apontamentos de cada linha
    sourceTable = LoadSourceData(
      ingestManifest = ingestManifest,
      sourceDataFile = sourceDataFile,
      sourceDataLayout = sourceDataLayout,
      tableStructure = tableStructure
    )
  )

  # Retorna a lista de targets da fase Extraction para o BuildPipeline
  return(pipelineExtraction)
}
####
## Fim
#
