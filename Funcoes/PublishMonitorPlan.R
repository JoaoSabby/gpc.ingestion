#' @title Publicar o plano do monitor da carga em andamento
#'
#' @usage
#' PublishMonitorPlan()
#'
#' @description
#' Monta o plano lido pelo monitor (Voila) para a carga em andamento, com a execução, a
#' tabela, o mês, os serviços, as fontes de acompanhamento e os passos do pipeline com
#' suas dependências, e o grava em JSON no arquivo configurado em
#' \code{voila_pipeline_plan_file}.
#'
#' @details
#' A função não recebe argumentos: tudo vem do armazenamento da configuração
#' (\code{ConfigGet}) e do próprio projeto \code{targets} em execução. O fluxo é:
#'
#' 1. **Carga em andamento.** Lê \code{pipeline_ingestion_table}, com \code{TABLE_CODE} e
#'    \code{DATA_REFERENCIA}.
#' 2. **Passos do pipeline.** \code{\link{ReadPipelineSteps}} lê, na pasta
#'    \code{Funcoes} vizinha ao script de \code{tar_path_script()}, os passos de todas as
#'    fases, com \code{STEP}, \code{STEP_FUNCTION}, \code{PHASE} e \code{STAGE}.
#' 3. **Dependências.** Para cada fase, o arquivo \code{BuildPipeline<Fase>.R} é
#'    analisado por \code{parse()}; no corpo da função, a atribuição cujo valor é a
#'    chamada de \code{tar_plan()} fornece os nós, nomeados pelo target. As dependências
#'    de um passo são os nomes citados no comando do nó (\code{all.vars()}) que também
#'    são passos do pipeline. O código das fases não é executado.
#' 4. **Plano.** Lista com \code{PLAN_VERSION = 1}, \code{RUN} (\code{ingest_run_id}),
#'    \code{PROCESS} (\code{ingest_process}), \code{PIPELINE} (código da tabela),
#'    \code{DETAIL} (mês), \code{STORE} (caminho absoluto de \code{tar_path_store()}),
#'    \code{WORKERS} (\code{ingestion_workers}), \code{SERVICES} (uma linha por serviço de
#'    \code{monitor_services}), \code{SOURCES} (adaptador \code{targets}, log
#'    \code{logger/pipeline.log} e pasta \code{telemetry}) e \code{STEPS} (passos com
#'    \code{STEP}, \code{OPERATION}, \code{PHASE}, \code{STAGE} e \code{DEPENDS}).
#' 5. **Gravação.** A pasta do arquivo é garantida por \code{\link{DirCreate}}; o JSON é
#'    gravado em \code{<arquivo>.tmp} por \code{write_json()} e depois renomeado para o
#'    nome final, de modo que o monitor nunca lê um arquivo incompleto.
#'
#' Cada bloco registra sua etapa no log do pipeline por \code{LoggerPipelineBlock()}.
#'
#' ::: {.callout-note}
#' A troca por \code{file.rename()} é atômica quando o temporário e o destino estão no
#' mesmo sistema de arquivos, o que é garantido por ambos ficarem na mesma pasta. Se a
#' troca falhar, a função interrompe com erro e o plano anterior permanece.
#' :::
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(PublishMonitorPlan, code = FALSE), "PublishMonitorPlan")`
#'
#' @return \code{tibble} de uma linha com \code{TABLE_CODE}, \code{DATA_REFERENCIA}
#'   (\code{Date}) e \code{PLAN_FILE} (caminho do arquivo do plano gravado).
#'
#' @seealso \code{\link{ReadPipelineSteps}}, \code{\link{DirCreate}},
#'   \code{\link{BuildPipeline}}, \code{\link[jsonlite]{write_json}},
#'   \code{\link[targets]{tar_path_script}}, \code{\link[targets]{tar_path_store}}
#'
#' @references
#' Ooms, J. (2014). The jsonlite Package: A Practical and Consistent Mapping Between
#' JSON Data and R Objects. \url{https://arxiv.org/abs/1403.2805}
#'
#' Bray, T. (2017). RFC 8259: The JavaScript Object Notation (JSON) Data Interchange
#' Format. \url{https://www.rfc-editor.org/rfc/rfc8259}
#'
#' The Open Group (2018). POSIX.1-2017: rename.
#' \url{https://pubs.opengroup.org/onlinepubs/9699919799/functions/rename.html}
#'
#' Landau, W. M. (2021). The targets R package. Journal of Open Source Software, 6(57),
#' 2959. \url{https://doi.org/10.21105/joss.02959}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' monitorPlanFile <- PublishMonitorPlan()
#' }
#'
#' @export
PublishMonitorPlan <- function(){

  ## Identifica a tabela e o mes da carga em andamento
  LoggerPipelineBlock("Identifica a tabela e o mes da carga em andamento")
  ingestionTable <- ConfigGet("pipeline_ingestion_table")

  ## Le os passos do pipeline com fase, etapa e funcao, na ordem das fases
  LoggerPipelineBlock("Le os passos do pipeline com fase, etapa e funcao, na ordem das fases")

  # Pasta das funcoes do projeto do _targets.R
  dirFunctions <- file.path(dirname(tar_path_script()), "Funcoes")

  # Passos de todas as fases
  pipelineSteps <- ReadPipelineSteps(dirFunctions)

  ## Le as dependencias de cada passo: os targets citados no comando do no
  LoggerPipelineBlock("Le as dependencias de cada passo: os targets citados no comando do no")

  # Arquivos das fases do pipeline
  phaseFiles <- file.path(dirFunctions, paste0("BuildPipeline", unique(pipelineSteps$PHASE), ".R"))

  # Comando de cada no, lido da chamada do tar_plan no corpo da funcao da fase
  nodeCommands <- map(
    .x = phaseFiles,
    .f = function(phaseFile){

      # Corpo da funcao da fase
      phaseBody <- as.list(parse(phaseFile)[[1L]][[3L]][[3L]])

      # Atribuicao cujo valor e a chamada do tar_plan
      planAssign <- Find(
        f = function(phaseStatement){

          # Comando de atribuicao com <-
          isAssign <- is.call(phaseStatement) && identical(
            x = phaseStatement[[1L]],
            y = as.name("<-")
          )

          # Atribuicao cujo valor e a chamada do tar_plan
          isPlanAssign <- isAssign && is.call(phaseStatement[[3L]]) && identical(
            x = phaseStatement[[3L]][[1L]],
            y = as.name("tar_plan")
          )

          # Retorna se o comando e a atribuicao do tar_plan
          return(isPlanAssign)
        },
        x = phaseBody
      )

      # Nos do tar_plan, nomeados pelo target
      planNodes <- as.list(planAssign[[3L]])[-1L]

      # Retorna os comandos dos nos da fase
      return(planNodes)
    }
  ) |>
    list_flatten()

  # Targets citados no comando de cada no que sao passos do pipeline
  stepDepends <- map(
    .x = nodeCommands[pipelineSteps$STEP],
    .f = function(nodeCommand){

      # Targets citados no comando que tambem sao passos, protegidos como vetor no tibble
      nodeDepends <- I(intersect(
        x = all.vars(nodeCommand),
        y = pipelineSteps$STEP
      ))

      # Retorna as dependencias do passo
      return(nodeDepends)
    }
  )

  ## Monta o plano do monitor com a carga, os servicos, as fontes e os passos
  LoggerPipelineBlock("Monta o plano do monitor com a carga, os servicos, as fontes e os passos")

  # Passos no formato do plano
  planSteps <- tibble(
    STEP = pipelineSteps$STEP,
    OPERATION = pipelineSteps$STEP_FUNCTION,
    PHASE = pipelineSteps$PHASE,
    STAGE = pipelineSteps$STAGE,
    DEPENDS = unname(stepDepends)
  )

  # Plano lido pelo monitor; os servicos do config.yaml viram uma linha por servico, qualquer
  # que seja a forma lida do YAML
  monitorPlan <- list(
    PLAN_VERSION = 1L,
    RUN = ConfigGet("ingest_run_id"),
    PROCESS = ConfigGet("ingest_process"),
    PIPELINE = ingestionTable$TABLE_CODE,
    DETAIL = as.character(ingestionTable$DATA_REFERENCIA),
    STORE = normalizePath(tar_path_store()),
    WORKERS = ConfigGet("ingestion_workers"),
    SERVICES = bind_rows(ConfigGet("monitor_services")),
    SOURCES = list(
      ADAPTER = "targets",
      LOGGER = "logger/pipeline.log",
      TELEMETRY = "telemetry"
    ),
    STEPS = planSteps
  )

  ## Grava o plano com nome temporario e renomeia, para o monitor nao ler o arquivo incompleto
  LoggerPipelineBlock("Grava o plano com nome temporario e renomeia, para o monitor nao ler o arquivo incompleto")

  # Arquivo do plano lido pelo Voila, do config.yaml
  planFile <- ConfigGet("voila_pipeline_plan_file")

  # Pasta do plano, criada quando ausente
  DirCreate(dirname(planFile))

  # Arquivo temporario na mesma pasta
  planTemp <- paste0(planFile, ".tmp")

  # Grava o plano no arquivo temporario
  write_json(
    x = monitorPlan,
    path = planTemp,
    auto_unbox = TRUE,
    pretty = TRUE,
    dataframe = "rows"
  )

  # Troca o arquivo temporario pelo plano
  isRenamed <- file.rename(
    from = planTemp,
    to = planFile
  )

  # Interrompe quando a troca falha
  if(!isRenamed){
    cli_abort("Não foi possível gravar o plano do monitor em {.path {planFile}}.")
  }

  ## Monta o retorno com a carga e o arquivo do plano
  monitorPlanFile <- tibble(
    TABLE_CODE = ingestionTable$TABLE_CODE,
    DATA_REFERENCIA = as_date(ingestionTable$DATA_REFERENCIA),
    PLAN_FILE = planFile
  )

  # Retorna a carga e o arquivo do plano
  return(monitorPlanFile)
}
####
## Fim
#
