#' @title Apagar uma pasta e conferir a remoção
#'
#' @usage
#' DirDelete(path)
#'
#' @description
#' Apaga a pasta com todo o seu conteúdo e interrompe quando a pasta ainda existe ao
#' final.
#'
#' @details
#' A remoção usa \code{dir_delete()} do pacote \code{fs}. O erro do sistema (permissão,
#' arquivo em uso) é guardado e, se a pasta ainda existir depois da tentativa, a função
#' interrompe com \code{cli_abort()}, tendo esse erro como causa (\code{parent}) e
#' apontando a função que a chamou. Substitui \code{unlink(recursive = TRUE)}, que falha
#' em silêncio.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(DirDelete, code = FALSE), "DirDelete")`
#'
#' @param path Texto com o caminho da pasta.
#'
#' @return Sem valor (\code{invisible()}).
#'
#' @seealso \code{\link{DirCreate}}
#'
#' @references
#' fs: Cross-Platform File System Operations Based on libuv.
#' \url{https://fs.r-lib.org/}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' DirDelete(file.path(tar_path_store(), "extracted_txt"))
#' }
#'
#' @export
DirDelete <- function(path){

  ## Apaga a pasta com todo o seu conteudo

  # Guarda o erro do sistema (permissao, arquivo em uso) como causa
  dirError <- tryCatch(
    expr = {
      dir_delete(path)
      NULL
    },
    error = function(e) e
  )

  ## Confere a pasta e interrompe quando ela ainda existe

  # Aborta com o erro do sistema como causa, apontando a funcao que chamou
  if(dir_exists(path)){
    cli_abort(
      "Não foi possível apagar a pasta {.path {path}}.",
      parent = dirError,
      call = caller_env()
    )
  }

  # Retorna sem valor
  return(invisible())
}
####
## Fim
#
