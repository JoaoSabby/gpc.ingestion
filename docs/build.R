#' @title Construção do Tech Guide do gpc.ingestion
#'
#' @description
#' Gera as páginas de referência e renderiza o livro em `_tech_guide/`; opcionalmente,
#' gera também o PDF.
#'
#' @details
#' Executado na pasta `docs/` (RStudio Server ou terminal):
#'
#' ```r
#' source("build.R", encoding = "UTF-8")
#' ```
#'
#' 1. Gera as páginas das funções em `referencia/funcoes/` (`scripts/funcoes.R`), com a
#'     `RenderRoxygenToQuarto()` da Predictive Factory, localizada pela variável
#'     `GI_RENDER_ROXYGEN`.
#' 1. Gera a referência dos templates SQL e do script de instalação (`scripts/templates.R`).
#' 1. Renderiza o livro em `_tech_guide/` com o Quarto CLI.
#' 1. Com `GI_PDF=true`, gera também o PDF (`buildPdf.R`).
#'
#' Os diagramas das funções exigem os pacotes \pkg{flow} e \pkg{chromote}; as funções
#' corporativas chamadas são lidas da pasta indicada em `R_DIR_GERAIS`.
#'
#' Não instala pacotes e não acessa a internet.
#'
#' @references
#' Quarto. Books. \url{https://quarto.org/docs/books/}
#'
#' @md
#'
#' @author
#' {{< include /authors/authors.qmd >}}

# Confere a pasta de execucao e o Quarto CLI
if(!file.exists("_quarto.yml")){
  stop("Execute o script a partir da pasta docs, que contem _quarto.yml.")
}
quartoPath <- Sys.which("quarto")
if(!nzchar(quartoPath)){
  stop("Quarto CLI nao encontrado no PATH da sessao R.")
}

# Paginas de referencia geradas dos cabecalhos do codigo
source("scripts/funcoes.R", encoding = "UTF-8")
source("scripts/templates.R", encoding = "UTF-8")

# Livro em HTML
renderStatus <- system2(quartoPath, "render")
if(renderStatus != 0L){
  stop("A renderizacao do livro nao foi concluida.")
}

# PDF opcional
if(identical(tolower(Sys.getenv("GI_PDF", "false")), "true")){
  source("buildPdf.R", encoding = "UTF-8")
}
message("Livro gerado em _tech_guide/index.html (abra com dois cliques).")
