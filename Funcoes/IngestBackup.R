#' @title Ingerir uma tabela a partir do backup (marcador)
#'
#' @usage
#' IngestBackup()
#'
#' @description
#' Marca o lugar da futura task de carga de uma tabela a partir do backup, em histórico
#' completo ou em recarga de um mês, pelo mesmo \code{\link{RunPipeline}} da
#' \code{\link{IngestCurrent}}.
#'
#' @details
#' A função ainda não tem implementação e não executa nenhuma operação; existe apenas
#' para reservar o nome e o contrato da task.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(IngestBackup, code = FALSE), "IngestBackup")`
#'
#' @return \code{FALSE}, sempre, pois nada é processado.
#'
#' @seealso \code{\link{IngestCurrent}}, \code{\link{RunPipeline}}
#'
#' @references
#' DAMA International (2017). DAMA-DMBOK: Data Management Body of Knowledge, 2nd ed.,
#' cap. 8 (Data Integration and Interoperability). Technics Publications.
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' IngestBackup()
#' }
#'
#' @export
IngestBackup <- function(){

  ## Implementacao futura: carga de uma tabela a partir do backup, em historico completo ou
  ## recarga de um mes, pelo mesmo RunPipeline da IngestCurrent

  # Retorna sem processamento
  return(FALSE)
}
####
## Fim
#
