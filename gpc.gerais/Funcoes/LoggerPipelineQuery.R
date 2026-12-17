#' @title Registrar no log do pipeline um SQL executado
#'
#' @usage
#' LoggerPipelineQuery(...)
#'
#' @description
#' Grava no log do pipeline um registro \code{INFO} de um SQL executado, com a função
#' do pipeline que o executou (\code{OPERATION}) e os campos informados, como
#' \code{TEMPLATE}, \code{SQL}, \code{ROWS} ou \code{TABLE_NAME}.
#'
#' @details
#' Fora de um pipeline \code{targets} em execução, nada é gravado. A \code{OPERATION} é
#' a função mais interna da pilha de chamadas com nome em PascalCase fora das famílias
#' \code{Duckdb}, \code{Db}, \code{LoggerPipeline}, \code{Template} e \code{Hook}; sem
#' nenhuma, fica vazia. Uma falha na gravação emite aviso por \code{cli_warn()} e o
#' processo segue. É chamada pelas funções \code{Duckdb*}, \code{\link{DbCollect}} e
#' \code{\link{DbPull}} quando \code{logger = TRUE}.
#'
#' O registro leva também os perfis do DuckDB gravados desde o registro anterior, lidos
#' por \code{\link{LoggerPipelineProfile}}: \code{PROFILE_CLIENTE} (conexão do processo),
#' \code{PROFILE_DK} e \code{PROFILE_IM} (sessões dos servidores Quack), cada um só
#' quando o comando gerou o perfil.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(LoggerPipelineQuery, code = FALSE), "LoggerPipelineQuery")`
#'
#' @param ... Campos do registro, nomeados em maiúsculas (por exemplo, \code{SQL =
#'   querySQL}).
#'
#' @return \code{invisible(TRUE)} ao gravar, ou \code{FALSE} fora de um pipeline em
#'   execução.
#'
#' @seealso \code{\link{LoggerPipelineBlock}}, \code{\link{LoggerPipelineProfile}},
#'   \code{\link{DbCollect}}, \code{\link{DuckdbGetQueryTemplate}}
#'
#' @references
#' logger: A Lightweight, Modern and Flexible Logging Utility.
#' \url{https://daroczig.github.io/logger/}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' LoggerPipelineQuery(SQL = querySQL, ROWS = as.integer64(nrow(queryResult)))
#' }
#'
#' @export
LoggerPipelineQuery <- function(...){

  ## Registra somente dentro de um pipeline em execucao, onde o logger esta configurado
  if(!tar_active()){
    return(FALSE)
  }

  ## Identifica a funcao do pipeline que executou o SQL

  # Funcoes na pilha de chamadas, da mais externa para a mais interna
  callNames <- map_chr(
    .x = as.list(sys.calls()),
    .f = function(stackCall) deparse1(stackCall[[1L]])
  )

  # Funcoes do projeto, fora das familias de acesso ao banco, de log e de hooks
  isOperation <- str_detect(
    string = callNames,
    pattern = "^[A-Z][A-Za-z0-9_]*$"
  ) & !str_detect(
    string = callNames,
    pattern = "^(Duckdb|Db|LoggerPipeline|Template|Hook)"
  )

  # Funcao mais interna entre elas
  operationName <- last(
    x = callNames[isOperation],
    default = ""
  )

  ## Limita o SQL para que uma linha do log nao fique enorme

  # Campos do registro
  queryFields <- list(...)

  # SQL cortado em 4000 caracteres, com a marca do corte no fim
  queryFields <- modify_at(
    .x = queryFields,
    .at = "SQL",
    .f = str_trunc,
    width = 4000L,
    ellipsis = " [cortado]"
  )

  ## Grava o registro do SQL com os perfis; uma falha na gravacao avisa e o processo segue
  tryCatch(
    expr = exec(
      .fn = log_info,
      OPERATION = operationName,
      !!!queryFields,
      !!!LoggerPipelineProfile()
    ),
    error = function(loggerError){
      cli_warn("Falha ao gravar o registro do SQL no log: {conditionMessage(loggerError)}")
    }
  )

  # Retorna ao concluir o registro
  return(invisible(TRUE))
}
####
## Fim
#
