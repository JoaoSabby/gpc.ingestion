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
