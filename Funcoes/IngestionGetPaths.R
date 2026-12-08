#' @title Obter os caminhos do processo de importação
#'
#' @usage
#' IngestionGetPaths()
#'
#' @description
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
#' @section Fluxo lógico:
#' 1. Monta e devolve a lista de caminhos.
#'
#' @section Funções chamadas:
#' Nenhuma.
#'
#' @returns Lista nomeada com os elementos `input`, `backup` e `store`, cada um um texto
#'   com o caminho absoluto da pasta.
#'
#' @examples
#' \dontrun{
#' IngestionGetPaths()$input
#' }
#'
#' @seealso [IngestionFindReferenceDate()], [IngestionFinishRun()]
#'
#' @references
#' Plano de produção, seção 4 (estrutura e caminhos).
#'
#' @export
IngestionGetPaths <- function() {

  # Pastas de entrada, backup e store do servidor de producao
  list(
    input = "/soft/bdq/data/Entrada/extratoresantigos",
    backup = "/soft/bdq/backup/csv",
    store = "/soft/bdq/data/ufrgs/gpc.ingestion"
  )
}
####
## Fim
#
