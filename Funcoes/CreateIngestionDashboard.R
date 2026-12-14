#' @title Gerar o painel HTML da ingestão
#'
#' @usage
#' CreateIngestionDashboard(ingestionResults)
#'
#' @description
#' Gera o painel HTML autocontido de acompanhamento da ingestão, com as abas de visão
#' geral, eventos, auditoria, perfil, drift, reconciliação e execução.
#'
#' @details
#' Lê o histórico com \code{\link{ReadIngestionHistory}}, a duração dos passos com
#' \code{\link{ReadStepDurations}} e o drift com \code{\link{DetectProfileDrift}},
#' monta o seletor de tabelas (as da execução primeiro) e grava o arquivo na pasta
#' \code{path_report}.
#'
#' Uma falha na geração vira aviso e não interrompe a task, pois o painel é só de
#' acompanhamento. O painel é de acompanhamento e, por ora, não é chamado pela
#' IngestCurrent.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(CreateIngestionDashboard, code = FALSE), "CreateIngestionDashboard")`
#'
#' @param ingestionResults \code{tibble} com o resultado de cada tabela na execução.
#'
#' @return Texto com o caminho do arquivo do painel, ou \code{NA} quando não foi
#'   gerado.
#'
#' @seealso \code{\link{CreateDashboardOverview}}, \code{\link{SaveHtmlStandalone}}
#'
#' @references
#' Posit. bslib: Custom Bootstrap Sass themes for shiny and rmarkdown.
#' \url{https://rstudio.github.io/bslib/}
#'
#' Lin, G. reactable: Interactive Data Tables for R.
#' \url{https://glin.github.io/reactable/}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' dashboardFile <- CreateIngestionDashboard(ingestionResults)
#' }
#'
#' @export
CreateIngestionDashboard <- function(ingestionResults){

  ## Gera o painel; a falha dele vira aviso e nao interrompe a task, pois e de acompanhamento
  dashboardFile <- tryCatch(
    expr = {

      ## Le o historico

      # Execucao da task
      taskRunId <- first(ingestionResults$EVENT_RUN_ID)

      # Historico do Oracle
      ingestionHistory <- ReadIngestionHistory()

      # Eventos de todo o historico
      loadEvents <- ingestionHistory$loadEvents

      # Interrompe quando nao ha evento registrado
      if(nrow(loadEvents) == 0L){
        cli_abort("Nenhum evento em {.val DI_LOAD_EVENT}.")
      }

      # Duracao dos passos dos stores em disco
      stepDurations <- ReadStepDurations(loadEvents)

      # Drift do perfil das colunas
      profileDrift <- DetectProfileDrift(ingestionHistory$profileHistory)

      ## Define os textos das tabelas interativas em portugues, so durante a montagem do painel
      previousOptions <- options(
        reactable.language = reactableLang(
          searchPlaceholder  = "Buscar",
          noData             = "Sem registros",
          pageNext           = "Próxima",
          pagePrevious       = "Anterior",
          pageInfo           = "{rowStart}–{rowEnd} de {rows} linhas",
          pageSizeOptions    = "Mostrar {rows}",
          filterPlaceholder  = "Filtrar",
          detailsExpandLabel = "Ver detalhes"
        )
      )
      on.exit(options(previousOptions), add = TRUE)

      ## Monta o seletor de tabelas, com as da execucao primeiro

      # Eventos desta execucao
      runEventIds <- ingestionResults$ID_DI_LOAD_EVENT[!is.na(ingestionResults$ID_DI_LOAD_EVENT)]

      # Tabelas desta execucao seguidas das demais, em ordem
      runTables <- unique(loadEvents$TABLE_NAME[loadEvents$ID_DI_LOAD_EVENT %in% runEventIds])

      # Acrescenta as demais tabelas, em ordem
      tableNames <- unique(c(runTables, sort(unique(loadEvents$TABLE_NAME))))

      # Seletor
      tableSelect <- tags$select(
        id = "gi-table-select",
        class = "form-select form-select-sm",
        `aria-label` = "Tabela",
        map(
          .x = tableNames,
          .f = function(tableName) tags$option(value = tableName, tableName)
        )
      )

      ## Monta a pagina com uma aba por assunto; o seletor vale para as abas por tabela

      # Rodape com as fontes do painel
      footerText <- paste0(
        "Gerado em ", FormatDashboardTime(Sys.time()),
        " a partir de DI_LOAD_EVENT, DI_LOAD_MANIFEST, DI_LOAD_AUDIT, ",
        "DI_LOAD_PROFILE e dos stores do targets"
      )

      # Pagina
      dashboardPage <- page_navbar(
        title = tags$span("gpc.ingestion", tags$small("Painel da ingestão")),
        theme = CreateDashboardTheme(),
        header = htmlDependency(
          name = "gi-dashboard",
          version = "1.0.0",
          src = c(file = normalizePath(file.path("Sources", "dashboard"))),
          script = "dashboard.js",
          stylesheet = "dashboard.css"
        ),
        footer = div(class = "gi-footer", footerText),
        nav_panel(
          "Visão geral",
          CreateDashboardOverview(
            ingestionResults = ingestionResults,
            taskRunId        = taskRunId,
            loadEvents       = loadEvents
          )
        ),
        nav_panel(
          "Eventos",
          CreateDashboardEvents(
            loadEvents = loadEvents,
            tableNames = tableNames
          )
        ),
        nav_panel(
          "Audit",
          CreateDashboardAudit(
            ingestionHistory = ingestionHistory,
            tableNames       = tableNames
          )
        ),
        nav_panel(
          "Profile",
          CreateDashboardProfile(
            profileHistory = ingestionHistory$profileHistory,
            tableNames     = tableNames
          )
        ),
        nav_panel(
          "Drift",
          CreateDashboardDrift(
            profileDrift = profileDrift,
            tableNames   = tableNames
          )
        ),
        nav_panel(
          "Reconciliação",
          CreateDashboardReconciliation(
            loadEvents = loadEvents,
            tableNames = tableNames
          )
        ),
        nav_panel(
          "Execução",
          CreateDashboardExecution(
            stepDurations = stepDurations,
            runEventIds   = runEventIds
          )
        ),
        nav_spacer(),
        nav_item(tags$label(class = "gi-table-picker", "Tabela", tableSelect))
      )

      ## Grava o arquivo da execucao e a copia com o painel mais recente

      # Instante da geracao no nome do arquivo (AAAAMMDDTHHMMSS)
      fileStamp <- str_remove_all(format_ISO8601(Sys.time()), "[-:]")

      # Arquivo da execucao
      runDashboardFile <- file.path(
        ConfigGet("path_report"),
        paste0("painel_ingestao_", fileStamp, "_", taskRunId, ".html")
      )

      # Grava a pagina autocontida
      SaveHtmlStandalone(
        htmlPage  = dashboardPage,
        htmlFile  = runDashboardFile,
        pageTitle = "Painel da ingestão"
      )

      # Copia como painel mais recente
      file.copy(
        from      = runDashboardFile,
        to        = file.path(ConfigGet("path_report"), "painel_ingestao.html"),
        overwrite = TRUE
      )

      # Informa o arquivo gerado
      cli_inform("Painel de acompanhamento: {.file {runDashboardFile}}.")

      # Retorna o arquivo da execucao
      runDashboardFile
    },
    error = function(dashboardError){

      # Mensagem do erro
      errorMessage <- conditionMessage(dashboardError)

      # Avisa sem interromper a task
      cli_warn("O painel de acompanhamento não foi gerado: {errorMessage}")

      # Retorna ausente
      return(NA_character_)
    }
  )

  # Retorna o caminho do painel; ausente quando nao foi gerado
  return(dashboardFile)
}
####
## Fim
#
