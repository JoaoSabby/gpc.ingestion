#' @title Criar uma pasta e conferir a criação
#'
#' @usage
#' DirCreate(path)
#'
#' @description
#' Cria a pasta e as pastas acima dela, com permissão 775, e interrompe quando a pasta
#' não existe ao final.
#'
#' @details
#' A criação usa \code{dir_create()} do pacote \code{fs}, com \code{recurse = TRUE}; pasta
#' já existente não é erro. O erro do sistema (permissão, disco, arquivo com o mesmo nome)
#' é guardado e, se a pasta não existir depois da tentativa, a função interrompe com
#' \code{cli_abort()}, tendo esse erro como causa (\code{parent}) e apontando a função que
#' a chamou. Substitui \code{dir.create(showWarnings = FALSE)}, que falha em silêncio.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(DirCreate, code = FALSE), "DirCreate")`
#'
#' @param path Texto com o caminho da pasta.
#'
#' @return Sem valor (\code{invisible()}).
#'
#' @seealso \code{\link{DirDelete}}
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
#' DirCreate(file.path(tar_path_store(), "extracted_txt"))
#' }
#'
#' @export
DirCreate <- function(path){

  ## Cria a pasta e as pastas acima dela, com permissao 775

  # Guarda o erro do sistema (permissao, disco, arquivo com o mesmo nome) como causa
  dirError <- tryCatch(
    expr = {
      dir_create(
        path = path,
        mode = "775",
        recurse = TRUE
      )
      NULL
    },
    error = function(e) e
  )

  ## Confere a pasta e interrompe quando ela nao existe

  # Aborta com o erro do sistema como causa, apontando a funcao que chamou
  if(!dir_exists(path)){
    cli_abort(
      "Não foi possível criar a pasta {.path {path}}.",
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
