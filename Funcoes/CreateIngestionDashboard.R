CreateIngestionDashboard <- function(ingestionResults, taskRunId, pipelineConfig){

  ## O painel e de acompanhamento: a falha dele vira aviso e nao interrompe a task
  tryCatch(
    {
      ## Historico do Oracle, duracao dos passos e drift do perfil
      ingestionHistory <- ReadIngestionHistory(pipelineConfig)
      loadEvents <- ingestionHistory$loadEvents
      if(nrow(loadEvents) == 0L){
        cli_abort("Nenhum evento em {.val DI_LOAD_EVENT}.")
      }
      stepDurations <- ReadStepDurations(loadEvents, pipelineConfig)
      profileDrift <- DetectProfileDrift(ingestionHistory$profileHistory, pipelineConfig)

      ## Textos das tabelas interativas em portugues, so durante a montagem do painel
      previousOptions <- options(reactable.language = reactableLang(
        searchPlaceholder = "Buscar", noData = "Sem registros", pageNext = "Próxima",
        pagePrevious = "Anterior", pageInfo = "{rowStart}\u2013{rowEnd} de {rows} linhas",
        pageSizeOptions = "Mostrar {rows}", filterPlaceholder = "Filtrar",
        detailsExpandLabel = "Ver detalhes"
      ))
      on.exit(options(previousOptions), add = TRUE)

      ## Tabelas do seletor, com as da execucao primeiro
      runEventIds <- ingestionResults$ID_DI_LOAD_EVENT
      runEventIds <- runEventIds[!is.na(runEventIds)]
      runTables <- unique(loadEvents$TABLE_NAME[loadEvents$ID_DI_LOAD_EVENT %in% runEventIds])
      tableNames <- unique(c(runTables, sort(unique(loadEvents$TABLE_NAME))))
      tableSelect <- tags$select(
        id = "gi-table-select", class = "form-select form-select-sm",
        `aria-label` = "Tabela",
        lapply(tableNames, function(tableName) tags$option(value = tableName, tableName))
      )

      ## Pagina com uma aba por assunto; o seletor vale para as abas por tabela
      dashboardPage <- page_navbar(
        title = tags$span("gpc.ingestion", tags$small("Painel da ingestão")),
        theme = CreateDashboardTheme(),
        header = htmlDependency(
          name = "gi-dashboard", version = "1.0.0",
          src = c(file = normalizePath(file.path("Sources", "dashboard"))),
          script = "dashboard.js", stylesheet = "dashboard.css"
        ),
        footer = div(class = "gi-footer", sprintf(
          "Gerado em %s a partir de DI_LOAD_EVENT, DI_LOAD_MANIFEST, DI_LOAD_AUDIT, %s",
          format(Sys.time(), "%d/%m/%Y %H:%M"),
          "DI_LOAD_PROFILE e dos stores do targets"
        )),
        nav_panel("Visão geral",
          CreateDashboardOverview(ingestionResults, taskRunId, loadEvents, pipelineConfig)),
        nav_panel("Eventos", CreateDashboardEvents(loadEvents, tableNames)),
        nav_panel("Audit", CreateDashboardAudit(ingestionHistory, tableNames, pipelineConfig)),
        nav_panel("Profile",
          CreateDashboardProfile(ingestionHistory$profileHistory, tableNames, pipelineConfig)),
        nav_panel("Drift", CreateDashboardDrift(profileDrift, tableNames, pipelineConfig)),
        nav_panel("Reconciliação",
          CreateDashboardReconciliation(loadEvents, tableNames, pipelineConfig)),
        nav_panel("Execução", CreateDashboardExecution(stepDurations, runEventIds, pipelineConfig)),
        nav_spacer(),
        nav_item(tags$label(class = "gi-table-picker", "Tabela", tableSelect))
      )

      ## Arquivo da execucao e copia com o painel mais recente
      dashboardFile <- file.path(
        pipelineConfig$path_report,
        sprintf("painel_ingestao_%s_%s.html", format(Sys.time(), "%Y%m%d_%H%M%S"), taskRunId)
      )
      SaveHtmlStandalone(dashboardPage, dashboardFile, "Painel da ingestão")
      file.copy(dashboardFile, file.path(pipelineConfig$path_report, "painel_ingestao.html"),
        overwrite = TRUE)
      cli_inform("Painel de acompanhamento: {.file {dashboardFile}}.")
      dashboardFile
    },
    error = function(dashboardError){
      cli_warn(c(
        "O painel de acompanhamento nao foi gerado.",
        "x" = conditionMessage(dashboardError)
      ))
      NA_character_
    }
  )
}
####
## Fim
#
