SaveHtmlStandalone <- function(htmlPage, htmlFile, pageTitle){

  ## Valida o destino
  if(!is.character(htmlFile) || length(htmlFile) != 1L || !nzchar(htmlFile)){
    cli_abort("{.arg htmlFile} deve ser o caminho de um arquivo HTML.", call = caller_env())
  }

  ## Separa o corpo da pagina das dependencias HTML (CSS e JavaScript)
  callerEnv <- caller_env()
  renderedPage <- renderTags(htmlPage)
  htmlDependencies <- resolveDependencies(renderedPage$dependencies)

  ## Cada dependencia vira estilo e script embutidos na pagina
  inlineHead <- vapply(htmlDependencies, function(htmlDependency){
    dependencyDir <- if(is.null(htmlDependency$package)){
      htmlDependency$src$file
    } else {
      system.file(htmlDependency$src$file, package = htmlDependency$package)
    }
    if(is.null(dependencyDir) || !nzchar(dependencyDir)){
      cli_abort(
        "A dependencia {.val {htmlDependency$name}} nao tem arquivos locais.",
        call = callerEnv
      )
    }

    ## Estilos com as referencias url() locais convertidas em data URI
    styleFiles <- file.path(dependencyDir, unlist(htmlDependency$stylesheet))
    styleTags <- vapply(styleFiles, function(styleFile){
      styleText <- paste(readLines(styleFile, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
      styleText <- EmbedCssUrls(styleText, dirname(styleFile))
      sprintf("<style>\n%s\n</style>", styleText)
    }, character(1))

    ## Scripts com o fechamento de tag escapado
    scriptFiles <- file.path(dependencyDir, vapply(
      htmlDependency$script,
      function(dependencyScript){
        if(is.list(dependencyScript)) dependencyScript$src else dependencyScript
      },
      character(1)
    ))
    scriptTags <- vapply(scriptFiles, function(scriptFile){
      scriptText <- paste(readLines(scriptFile, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
      sprintf("<script>\n%s\n</script>", gsub("</script", "<\\/script", scriptText, fixed = TRUE))
    }, character(1))

    paste(c(styleTags, scriptTags, unlist(htmlDependency$head)), collapse = "\n")
  }, character(1))

  ## Nenhuma referencia externa pode restar na pagina
  pageHtml <- paste(
    "<!DOCTYPE html>",
    "<html lang=\"pt-BR\">",
    "<head>",
    "<meta charset=\"utf-8\">",
    "<meta name=\"viewport\" content=\"width=device-width, initial-scale=1\">",
    sprintf("<title>%s</title>", htmlEscape(pageTitle)),
    paste(inlineHead, collapse = "\n"),
    renderedPage$head,
    "</head>",
    "<body>",
    renderedPage$html,
    "</body>",
    "</html>",
    sep = "\n"
  )
  externalRefs <- regmatches(pageHtml, gregexpr(paste0(
    "<(script|link|img|iframe)[^>]+(src|href)=[\"']?(https?:)?//[^\"' >]+",
    "|url\\(\\s*['\"]?(https?:)?//[^'\")]+|@import\\s+['\"](https?:)?//[^'\"]+"
  ), pageHtml))[[1]]
  if(length(externalRefs) > 0L){
    cli_abort(c(
      "A pagina ainda referencia arquivos externos.",
      "x" = "{.val {head(externalRefs, 3)}}"
    ), call = caller_env())
  }

  ## Grava em arquivo temporario e troca de nome, para nao deixar pagina incompleta
  dir.create(dirname(htmlFile), recursive = TRUE, showWarnings = FALSE)
  partialFile <- paste0(htmlFile, ".partial")
  writeLines(enc2utf8(pageHtml), partialFile, useBytes = TRUE)
  if(!file.rename(partialFile, htmlFile)){
    unlink(partialFile)
    cli_abort("Nao foi possivel gravar {.file {htmlFile}}.", call = caller_env())
  }

  invisible(htmlFile)
}
####
## Fim
#
