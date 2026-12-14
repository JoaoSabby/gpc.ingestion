#' @title Gravar uma página HTML autocontida
#'
#' @usage
#' SaveHtmlStandalone(htmlPage, htmlFile, pageTitle)
#'
#' @description
#' Renderiza a página, embute no próprio HTML os estilos e scripts de todas as
#' dependências (com as referências \code{url()} locais em data URI) e grava o arquivo
#' sem nenhuma referência externa.
#'
#' @details
#' O destino deve ser um texto preenchido. As dependências são deduplicadas por versão;
#' a que não tem arquivos locais interrompe a gravação. Os estilos passam por
#' \code{\link{EmbedCssUrls}}, e os scripts têm o fechamento de tag escapado. Antes da
#' gravação, a página é conferida: referência externa restante interrompe. A gravação é
#' feita em \code{<htmlFile>.partial} e renomeada, para não deixar página incompleta.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(SaveHtmlStandalone, code = FALSE), "SaveHtmlStandalone")`
#'
#' @param htmlPage Página \code{htmltools} (\code{tagList} ou \code{tag}).
#' @param htmlFile Texto com o caminho do arquivo HTML de destino.
#' @param pageTitle Texto do título da página.
#'
#' @return \code{invisible(htmlFile)}.
#'
#' @seealso \code{\link{EmbedCssUrls}}, \code{\link{CreateIngestionDashboard}}
#'
#' @references
#' htmltools: Tools for HTML. \url{https://rstudio.github.io/htmltools/}
#'
#' WHATWG. HTML Living Standard. \url{https://html.spec.whatwg.org/}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' SaveHtmlStandalone(
#'   htmlPage = dashboardPage,
#'   htmlFile = "painel.html",
#'   pageTitle = "Ingestão"
#' )
#' }
#'
#' @export
SaveHtmlStandalone <- function(htmlPage, htmlFile, pageTitle){

  ## Valida o destino

  # Destino informado como texto preenchido
  isHtmlFile <- is_string(htmlFile) && nzchar(htmlFile)

  # Interrompe sem destino valido
  if(!isHtmlFile){
    cli_abort("{.arg htmlFile} deve ser o caminho de um arquivo HTML.", call = caller_env())
  }

  ## Separa o corpo da pagina das dependencias HTML (CSS e JavaScript)

  # Pagina renderizada
  renderedPage <- renderTags(htmlPage)

  # Dependencias sem repeticao de versao
  htmlDependencies <- resolveDependencies(renderedPage$dependencies)

  ## Embute cada dependencia como estilo e script na pagina

  # Ambiente da chamada, para o erro apontar a funcao chamadora
  callerEnv <- caller_env()

  # Monta estilo e script de cada dependencia
  inlineHead <- map_chr(
    .x = htmlDependencies,
    .f = function(htmlDependency){

      # Pasta dos arquivos da dependencia, local ou do pacote
      dependencyDir <- htmlDependency$src$file

      # Dependencia de pacote fica na pasta do pacote
      if(!is.null(htmlDependency$package)){
        dependencyDir <- system.file(htmlDependency$src$file, package = htmlDependency$package)
      }

      # Interrompe quando a dependencia nao tem arquivos locais
      if(!isTRUE(nzchar(dependencyDir))){
        cli_abort(
          "A dependência {.val {htmlDependency$name}} não tem arquivos locais.",
          call = callerEnv
        )
      }

      # Estilos com as referencias url() locais convertidas em data URI
      styleTags <- map_chr(
        .x = file.path(dependencyDir, unlist(htmlDependency$stylesheet)),
        .f = function(styleFile){

          # Texto do estilo com os arquivos embutidos
          styleText <- readLines(styleFile, warn = FALSE, encoding = "UTF-8") |>
            str_flatten(collapse = "\n") |>
            EmbedCssUrls(styleDir = dirname(styleFile))

          # Monta o estilo embutido
          styleTag <- paste0("<style>\n", styleText, "\n</style>")

          # Retorna o estilo embutido
          return(styleTag)
        }
      )

      # Arquivos de script; o item pode ser texto ou lista com src
      scriptFiles <- file.path(
        dependencyDir,
        map_chr(
          .x = htmlDependency$script,
          .f = function(dependencyScript){
            pluck(dependencyScript, "src", .default = dependencyScript)
          }
        )
      )

      # Scripts com o fechamento de tag escapado
      scriptTags <- map_chr(
        .x = scriptFiles,
        .f = function(scriptFile){

          # Texto do script sem fechamento de tag literal
          scriptText <- readLines(scriptFile, warn = FALSE, encoding = "UTF-8") |>
            str_flatten(collapse = "\n") |>
            str_replace_all(fixed("</script"), "<\\\\/script")

          # Monta o script embutido
          scriptTag <- paste0("<script>\n", scriptText, "\n</script>")

          # Retorna o script embutido
          return(scriptTag)
        }
      )

      # Junta estilos, scripts e cabecalho da dependencia
      dependencyHead <- str_flatten(
        string   = c(styleTags, scriptTags, unlist(htmlDependency$head)),
        collapse = "\n"
      )

      # Retorna o trecho da dependencia
      return(dependencyHead)
    }
  )

  ## Monta o documento completo
  pageHtml <- str_flatten(
    string = c(
      "<!DOCTYPE html>",
      "<html lang=\"pt-BR\">",
      "<head>",
      "<meta charset=\"utf-8\">",
      "<meta name=\"viewport\" content=\"width=device-width, initial-scale=1\">",
      paste0("<title>", htmlEscape(pageTitle), "</title>"),
      inlineHead,
      renderedPage$head,
      "</head>",
      "<body>",
      renderedPage$html,
      "</body>",
      "</html>"
    ),
    collapse = "\n"
  )

  ## Confere que nenhuma referencia externa restou na pagina

  # Padrao de script, link, imagem, quadro, url() e @import externos
  externalPattern <- paste0(
    "<(script|link|img|iframe)[^>]+(src|href)=[\"']?(https?:)?//[^\"' >]+",
    "|url\\(\\s*['\"]?(https?:)?//[^'\")]+|@import\\s+['\"](https?:)?//[^'\"]+"
  )

  # Primeiras referencias externas encontradas
  externalRefs <- head(str_extract_all(pageHtml, externalPattern)[[1L]], 3L)

  # Interrompe quando resta alguma referencia externa
  if(length(externalRefs) > 0L){
    cli_abort(
      "A página ainda referencia arquivos externos: {.val {externalRefs}}.",
      call = caller_env()
    )
  }

  ## Grava em arquivo temporario e troca de nome, para nao deixar pagina incompleta

  # Garante a pasta do arquivo
  dir.create(
    path         = dirname(htmlFile),
    recursive    = TRUE,
    showWarnings = FALSE
  )

  # Grava o arquivo parcial
  partialFile <- paste0(htmlFile, ".partial")
  writeLines(
    text     = enc2utf8(pageHtml),
    con      = partialFile,
    useBytes = TRUE
  )

  # Troca o nome do parcial pelo definitivo
  isRenamed <- file.rename(partialFile, htmlFile)

  # Interrompe e remove o parcial quando a troca falha
  if(!isRenamed){
    unlink(partialFile)
    cli_abort("Não foi possível gravar {.file {htmlFile}}.", call = caller_env())
  }

  # Retorna o caminho do arquivo gravado
  return(invisible(htmlFile))
}
####
## Fim
#
