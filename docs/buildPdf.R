#' @title Exportação do Tech Guide em PDF
#'
#' @description
#' Gera `tech_guide.pdf` a partir dos mesmos capítulos do site e o copia para
#' `_tech_guide/`, onde o menu lateral do site aponta para ele.
#'
#' @details
#' Executado na pasta `docs/`, depois do `build.R`, que gera as páginas de referência
#' incluídas no PDF. Requer XeLaTeX, o pacote LaTeX `fvextra` e as fontes IBM Plex em
#' `estilo/fontes/ttf/`.
#'
#' ```r
#' source("buildPdf.R", encoding = "UTF-8")
#' ```
#'
#' @references
#' Quarto. PDF Basics. \url{https://quarto.org/docs/output-formats/pdf-basics.html}
#'
#' @md
#'
#' @author
#' {{< include /authors/authors.qmd >}}

# Confere o Quarto CLI e o XeLaTeX
quartoPath <- Sys.which("quarto")
xelatexPath <- Sys.which("xelatex")
if(!nzchar(quartoPath) || !nzchar(xelatexPath)){
  stop("Quarto CLI e XeLaTeX devem estar disponiveis no PATH da sessao R.")
}

# PDF a partir de tech_guide.qmd
renderStatus <- system2(quartoPath, c("render", "tech_guide.qmd", "--to", "pdf"))
if(renderStatus != 0L){
  stop("A geracao do PDF nao foi concluida.")
}

# Copia para o site, quando ele ja foi gerado
if(dir.exists("_tech_guide")){
  file.copy("tech_guide.pdf", file.path("_tech_guide", "tech_guide.pdf"), overwrite = TRUE)
}
message("PDF gerado em tech_guide.pdf.")
