#' @title Renderizar um painel Quarto em HTML autocontido
#'
#' @usage
#' RenderQuartoPanel(qmdFile, panelFile, panelParams = NULL, panelTitle = NULL)
#'
#' @description
#' Executa o \code{quarto render} de um documento \code{.qmd} e grava o HTML autocontido
#' no arquivo indicado, com parâmetros e título opcionais.
#'
#' @details
#' O Quarto roda na pasta do documento, porque resolve o tema, o CSS e as fontes pela
#' pasta do \code{.qmd}; os arquivos intermediários são criados e removidos por ele
#' nessa pasta. O HTML vai para a pasta de \code{panelFile} (\code{--output-dir}), com o
#' nome de \code{panelFile} (\code{--output}). Cada elemento de \code{panelParams} vira
#' um \code{-P nome:valor}; \code{panelTitle} substitui o título do documento
#' (\code{-M title:...}).
#'
#' O executável \code{quarto} precisa estar no \code{PATH}. Falha do Quarto interrompe
#' com a saída dele na mensagem.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(RenderQuartoPanel, code = FALSE), "RenderQuartoPanel")`
#'
#' @param qmdFile Caminho completo do documento \code{.qmd}.
#' @param panelFile Caminho completo do HTML gerado.
#' @param panelParams Lista nomeada com os parâmetros do documento, ou \code{NULL}.
#' @param panelTitle Título do painel, ou \code{NULL} para manter o do documento.
#'
#' @return \code{invisible(TRUE)} depois de gravar o painel.
#'
#' @seealso \code{\link{CreateIngestionPanel}}, \code{\link{CreateGlobalPanel}}
#'
#' @references
#' Quarto: quarto render (command line).
#' \url{https://quarto.org/docs/reference/cli/render.html}
#'
#' Csárdi, G. processx: Execute and Control System Processes.
#' \url{https://processx.r-lib.org/}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' RenderQuartoPanel(
#'   qmdFile = "/soft/bdq/link/ufrgs/gpc.ingestion/Sources/painel_global/painel_global.qmd",
#'   panelFile = "/soft/bdq/data/ufrgs/gpc.ingestion/painel/painel_ingestao.html"
#' )
#' }
#'
#' @export
RenderQuartoPanel <- function(qmdFile, panelFile, panelParams = NULL, panelTitle = NULL){

  ## Monta os argumentos do quarto render

  # Um -P nome:valor por parametro do documento
  paramArgs <- unlist(map(
    .x = names(panelParams),
    .f = function(paramName) c("-P", paste0(paramName, ":", panelParams[[paramName]]))
  ))

  # Titulo do painel, quando informado
  titleArgs <- NULL
  if(!is.null(panelTitle)){
    titleArgs <- c("-M", paste0("title:", panelTitle))
  }

  # Documento, parametros, titulo e arquivo de saida
  quartoArgs <- c(
    "render", basename(qmdFile), "--quiet", paramArgs, titleArgs,
    "--output-dir", dirname(panelFile), "--output", basename(panelFile)
  )

  ## Renderiza o painel na pasta do documento; falha do Quarto interrompe com a saida dele
  run(
    command = "quarto",
    args = quartoArgs,
    wd = dirname(qmdFile),
    error_on_status = TRUE,
    stderr_to_stdout = TRUE
  )

  # Retorna depois de gravar o painel
  return(invisible(TRUE))
}
####
## Fim
#
