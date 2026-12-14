#' @title Montar o tema visual do painel
#'
#' @usage
#' CreateDashboardTheme()
#'
#' @description
#' Monta o tema Bootstrap 5 do painel com a paleta do \code{config.yaml}.
#'
#' @details
#' As fontes IBM Plex vêm do arquivo \code{dashboard.css}; a paleta vem de
#' \code{ConfigGet("report_palette")}.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(CreateDashboardTheme, code = FALSE), "CreateDashboardTheme")`
#'
#' @return Objeto \code{bs_theme} do \code{bslib}.
#'
#' @seealso \code{\link{CreateIngestionDashboard}}
#'
#' @references
#' Posit. bslib: Custom Bootstrap Sass themes for shiny and rmarkdown.
#' \url{https://rstudio.github.io/bslib/}
#'
#' Bootstrap 5 documentation. \url{https://getbootstrap.com/docs/5.3/}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' dashboardTheme <- CreateDashboardTheme()
#' }
#'
#' @export
CreateDashboardTheme <- function(){

  ## Monta o tema Bootstrap 5 com a paleta do painel; as fontes IBM Plex vem do dashboard.css
  dashboardTheme <- bs_theme(
    version         = 5,
    primary         = "#257de0",
    bg              = "#ffffff",
    fg              = "#191919",
    base_font       = "'IBM Plex Sans', system-ui, -apple-system, 'Segoe UI', sans-serif",
    code_font       = "'IBM Plex Mono', SFMono-Regular, Consolas, monospace",
    "navbar-bg"     = "#0e3d7e",
    "body-bg"       = "#f4f6f9",
    "border-radius" = ".5rem"
  )

  # Retorna o tema do painel
  return(dashboardTheme)
}
####
## Fim
#
