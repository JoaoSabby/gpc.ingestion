#' @title Ler os perfis do DuckDB para o registro do log
#'
#' @usage
#' LoggerPipelineProfile()
#'
#' @description
#' Lê os perfis do DuckDB gravados desde o último registro, do cliente e das sessões dos
#' servidores Quack, e devolve suas métricas como campos do registro do log do pipeline.
#'
#' @details
#' Os arquivos vêm da opção \code{gi.profiling_files}, definida pela
#' \code{\link{LoggerPipelineStart}}. Só os que existem são lidos: comando que não passou
#' por um servidor não grava o perfil dele.
#'
#' De cada perfil ficam os grupos \code{query}, \code{io}, \code{system} e
#' \code{storage}, sem a árvore de operadores e o otimizador; o \code{query.sql} é
#' cortado em 4000 caracteres. Os campos se chamam \code{PROFILE_CLIENTE},
#' \code{PROFILE_DK} e \code{PROFILE_IM}.
#'
#' Os arquivos lidos são removidos, para que o mesmo perfil não entre no registro
#' seguinte. Um SELECT interno do cliente (como a releitura do catálogo depois do
#' \code{quack_clear_cache}) pode ser o último perfil do servidor; o \code{query.sql}
#' mostra o que foi medido.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(LoggerPipelineProfile, code = FALSE), "LoggerPipelineProfile")`
#'
#' @return Lista nomeada com um elemento por perfil lido (\code{PROFILE_CLIENTE},
#'   \code{PROFILE_DK}, \code{PROFILE_IM}); vazia quando não há perfil.
#'
#' @seealso \code{\link{LoggerPipelineQuery}}, \code{\link{LoggerPipelineStart}}
#'
#' @references
#' DuckDB 2.0, Profiling. \url{https://duckdb.org/docs/2.0/dev/profiling}
#'
#' DuckDB 2.0, Quack. \url{https://duckdb.org/docs/2.0/quack/overview}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' exec(log_info, SQL = querySQL, !!!LoggerPipelineProfile())
#' }
#'
#' @export
LoggerPipelineProfile <- function(){

  ## Localiza os perfis gravados desde o ultimo registro

  # Arquivos do processo, definidos pela LoggerPipelineStart
  profilingFiles <- getOption("gi.profiling_files")

  # Somente os que existem: comando sem passagem pelo servidor nao grava o perfil dele
  profilingFiles <- profilingFiles[file.exists(profilingFiles)]

  ## Le as metricas de cada perfil

  # Grupos query, io, system e storage, sem a arvore de operadores e o otimizador
  profilingFields <- map(
    .x = profilingFiles,
    .f = \(profilingFile){

      # Perfil gravado pelo DuckDB em JSON
      profilingJson <- read_json(profilingFile)

      # SQL cortado em 4000 caracteres, com a marca do corte no fim
      profilingJson$query$sql <- str_trunc(
        string = profilingJson$query$sql,
        width = 4000L,
        ellipsis = " [cortado]"
      )

      # Grupos mantidos no log, sem os vazios
      profilingGroups <- compact(profilingJson[c("query", "io", "system", "storage")])

      # Retorna os grupos do perfil
      return(profilingGroups)
    }
  )

  # Campos PROFILE_CLIENTE, PROFILE_DK e PROFILE_IM
  names(profilingFields) <- paste0("PROFILE_", str_to_upper(names(profilingFiles)))

  ## Remove os perfis lidos

  # atalho: um SELECT interno do cliente (como a releitura do catalogo apos o
  # quack_clear_cache) pode ser o ultimo perfil do servidor; o query.sql do perfil mostra
  # o que foi medido. Remover evita que o perfil entre de novo no proximo registro
  file.remove(profilingFiles)

  # Retorna os perfis como campos do registro
  return(profilingFields)
}
####
## Fim
#
