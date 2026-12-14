#' @title Configurar o logger do pipeline no processo do nó
#'
#' @usage
#' LoggerPipelineStart()
#'
#' @description
#' Configura o logger do processo que executa o nó: nível \code{INFO}, uma linha JSON
#' por registro (JSON Lines) no arquivo \code{<store>/logger/pipeline.log} e, em todo
#' registro, o processo, a fase e a etapa do nó.
#'
#' @details
#' O layout grava primeiro \code{LOG_TIME}, \code{LOG_LEVEL} e \code{PROCESS_ID}. A
#' fase (\code{PHASE}) e a etapa (\code{STAGE}) são lidas dos arquivos
#' \code{BuildPipeline<Fase>.R} da pasta \code{Funcoes} do projeto do
#' \code{_targets.R}: a fase vem do nome do arquivo, e a etapa, do último comentário
#' \code{## <Etapa>:} antes da linha \code{<nó> = Funcao(}. O processo (\code{PROCESS})
#' vem de \code{ConfigGet("ingest_process")}, gravado pela task. Esses campos são
#' fixados no \code{log_formatter()} em volta de \code{formatter_json()}. A pasta
#' \code{logger} é criada pela \code{\link{RunPipeline}}.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(LoggerPipelineStart, code = FALSE), "LoggerPipelineStart")`
#'
#' @return \code{invisible(TRUE)} ao concluir a configuração.
#'
#' @seealso \code{\link{LoggerPipelineBlock}}, \code{\link{LoggerPipelineQuery}},
#'   \code{\link{HookBeforeOperation}}
#'
#' @references
#' logger: A Lightweight, Modern and Flexible Logging Utility.
#' \url{https://daroczig.github.io/logger/}
#'
#' JSON Lines. \url{https://jsonlines.org/}
#'
#' Bray, T. (2017). RFC 8259: The JavaScript Object Notation (JSON) Data Interchange
#' Format. \url{https://www.rfc-editor.org/rfc/rfc8259}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' LoggerPipelineStart()
#' }
#'
#' @export
LoggerPipelineStart <- function(){

  ## Configura o nivel, o layout e o arquivo do log

  # Registra a partir do nivel INFO
  log_threshold(INFO)

  # Uma linha JSON por registro, com instante, nivel e processo antes dos campos
  log_layout(layout_json_parser(
    fields = c(
      LOG_TIME = "time",
      LOG_LEVEL = "level",
      PROCESS_ID = "pid"
    )
  ))

  # Grava no arquivo do log na pasta logger do store, criada pela RunPipeline
  log_appender(appender_file(file.path(tar_path_store(), "logger", "pipeline.log")))

  ## Localiza o no em execucao no plano do pipeline

  # Arquivos das fases do pipeline, um por fase, na pasta Funcoes do projeto do _targets.R
  phaseFiles <- list.files(
    path = file.path(dirname(tar_path_script()), "Funcoes"),
    pattern = "^BuildPipeline[A-Z][A-Za-z]*[.]R$",
    full.names = TRUE
  )

  # Linhas de cada fase, com a fase tirada do nome do arquivo e a etapa do ultimo
  # comentario "## <Etapa>:" anterior a linha
  phaseLines <- map(
    .x = phaseFiles,
    .f = function(phaseFile){
      tibble(
        PHASE = str_remove_all(basename(phaseFile), "^BuildPipeline|[.]R$"),
        LINE_TEXT = readLines(phaseFile, warn = FALSE)
      ) |>
        mutate(STAGE = str_match(LINE_TEXT, "^\\s*## ([A-Za-z ]+):")[, 2L]) |>
        fill(STAGE)
    }
  ) |>
    list_rbind()

  # Linha do no em execucao, no formato "nome = Funcao("
  nodeLine <- phaseLines |>
    filter(str_detect(LINE_TEXT, paste0("^\\s*", tar_name(), " = [A-Za-z_][A-Za-z0-9_]*[(]"))) |>
    slice_head(n = 1L)

  ## Inclui em todo registro o processo, a fase e a etapa do no

  # Processo que chamou o pipeline, gravado pela task
  pipelineProcess <- ConfigGet("ingest_process")

  # Campos do contexto antes dos campos de cada registro
  log_formatter(function(..., .logcall = sys.call(), .topcall = sys.call(-1),
                         .topenv = parent.frame()){
    formatter_json(
      PROCESS = pipelineProcess,
      PHASE = nodeLine$PHASE,
      STAGE = nodeLine$STAGE,
      ...,
      .logcall = .logcall,
      .topcall = .topcall,
      .topenv = .topenv
    )
  })

  # Retorna ao concluir a configuracao
  return(invisible(TRUE))
}
####
## Fim
#
