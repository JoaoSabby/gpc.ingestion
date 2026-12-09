#' @title Obter os caminhos do processo de importação
#'
#' @usage
#' IngestionGetPaths()
#'
#' @description
#' `r lifecycle::badge("homologado")`
#'
#' Devolve, em um único lugar, as pastas de entrada dos ZIPs, de backup e do store do
#' `targets` usadas pela importação mensal.
#'
#' @details
#' Os caminhos são os do servidor de produção, definidos no plano de produção (seção
#' 4). Concentrá-los nesta função evita que o mesmo caminho seja escrito em mais de um
#' arquivo.
#'
#' | Elemento | Caminho |
#' | --- | --- |
#' | `input` | `/soft/bdq/data/Entrada/extratoresantigos` |
#' | `backup` | `/soft/bdq/backup/csv` |
#' | `store` | `/soft/bdq/data/ufrgs/gpc.ingestion` |
#'
#' @section Estrutura da Função:
#' `r flow_embed(flow_view(IngestionGetPaths, prefix = "##", code = FALSE,
#'   narrow = TRUE), "IngestionGetPaths_fluxo")`
#'
#' @section Funções Chamadas:
#' `r flow_embed(flow_view_deps(IngestionGetPaths, max_depth = 2,
#'   show_imports = "packages", lines = FALSE), "IngestionGetPaths_dependencias")`
#'
#' @section Ciclo de Vida:
#' Função em estágio homologado.
#'
#' @returns Lista nomeada com os elementos `input`, `backup` e `store`, cada um um texto
#'   com o caminho absoluto da pasta.
#'
#' @family Orchestration
#'
#' @seealso \code{\link{IngestionFindReferenceDate}}, \code{\link{IngestionFinishRun}}
#'
#' @references
#' Plano de produção, seção 4 (estrutura e caminhos).
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' IngestionGetPaths()$input
#' }
#'
#' @export
IngestionGetPaths <- function(){

  ## Pastas de entrada, backup e store do servidor de producao
  list(
    input = "/soft/bdq/data/Entrada/extratoresantigos",
    backup = "/soft/bdq/backup/csv",
    store = "/soft/bdq/data/ufrgs/gpc.ingestion"
  )
}
####
## Fim
#
