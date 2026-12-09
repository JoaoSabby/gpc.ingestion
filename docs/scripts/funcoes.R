#' @title Gerar e organizar a referência de funções do Tech Guide
#'
#' @description
#' Gera uma página por função R do gpc.ingestion e atualiza o índice da referência e a
#' lista de capítulos do livro, na ordem do pipeline.
#'
#' @details
#' Executado a partir da pasta `docs/` (por `build.R` ou `Rscript scripts/funcoes.R`).
#'
#' Entradas:
#'
#' - funções em `../Funcoes/` e `../gpc.gerais/Funcoes/`;
#' - `RenderRoxygenToQuarto()`, da Predictive Factory, no caminho da variável
#'     `GI_RENDER_ROXYGEN` (padrão: `../../gpc.predictive.factory/Sources/RenderRoxygenToQuarto.R`);
#' - `referencia/ordem-pipeline.csv`: grupo de cada função, na ordem do pipeline.
#' - funções corporativas de `gpc.gerais` (variável `R_DIR_GERAIS`, padrão:
#'     `/soft/bdq/link/ufrgs/gpc.gerais/Funcoes`), carregadas só para os diagramas de
#'     funções chamadas;
#'     os diagramas do pacote `flow` exigem também o pacote `chromote` e um navegador.
#'
#' Saídas:
#'
#' | Arquivo | Conteúdo |
#' |---|---|
#' | `referencia/funcoes/<Funcao>.qmd` | página de cada função |
#' | `_quarto.yml` | capítulos da referência, entre os marcadores |
#' | `referencia/_indice-funcoes.qmd` | tabelas por grupo, incluídas em `referencia/index.qmd` |
#' | `_referencia-pdf.qmd` | páginas das funções como seções, para o `tech_guide.qmd` |
#'
#' Função fora do CSV entra no grupo "Fora do pipeline", com aviso.
#'
#' @references
#' Wickham, H. et al. roxygen2: In-Line Documentation for R.
#' \url{https://roxygen2.r-lib.org/}
#'
#' Quarto. Books: Book Structure. \url{https://quarto.org/docs/books/book-structure.html}
#'
#' @md
#'
#' @author
#' {{< include /authors/authors.qmd >}}

# Garante leitura e gravacao em UTF-8
if(!isTRUE(l10n_info()[["UTF-8"]])){
  invisible(Sys.setlocale("LC_CTYPE", "C.UTF-8"))
}

# Caminhos de entrada e de saida
renderPath <- Sys.getenv(
  "GI_RENDER_ROXYGEN",
  file.path("..", "..", "gpc.predictive.factory", "Sources", "RenderRoxygenToQuarto.R")
)
funcoesDir <- file.path("referencia", "funcoes")
ordemPath <- file.path("referencia", "ordem-pipeline.csv")
marcadorInicio <- "# >>> funcoes: lista gerada por scripts/funcoes.R"
marcadorFim <- "# <<< funcoes"
avisoGerado <- "<!-- Gerado por scripts/funcoes.R a partir de referencia/ordem-pipeline.csv. -->"
if(!file.exists(renderPath)){
  stop("RenderRoxygenToQuarto.R nao encontrado em ", renderPath, " (variavel GI_RENDER_ROXYGEN)")
}

# Paginas das funcoes do ingestion e das funcoes gerais novas
source(renderPath, encoding = "UTF-8")
funcoesFiles <- c(
  list.files(file.path("..", "Funcoes"), pattern = "\\.R$", full.names = TRUE),
  list.files(file.path("..", "gpc.gerais", "Funcoes"), pattern = "\\.R$", full.names = TRUE)
)
unlink(funcoesDir, recursive = TRUE)
# Funcoes corporativas de gpc.gerais, carregadas apenas para os diagramas de funcoes chamadas
geraisFiles <- list.files(
  Sys.getenv("R_DIR_GERAIS", "/soft/bdq/link/ufrgs/gpc.gerais/Funcoes"),
  pattern = "\\.R$", full.names = TRUE
)
RenderRoxygenToQuarto(
  listFunctions = funcoesFiles,
  pathOutputQmd = funcoesDir,
  dependencyFiles = geraisFiles,
  badgeFiles = file.path("estilo", "lifecycle-homologado.svg")
)
unlink(file.path(funcoesDir, "index.qmd"))

# Paginas geradas e ordem definida no CSV; paginas fora do CSV vao para o fim
paginas <- tools::file_path_sans_ext(list.files(funcoesDir, pattern = "\\.qmd$"))
ordem <- utils::read.csv(ordemPath, encoding = "UTF-8", stringsAsFactors = FALSE)
semPagina <- setdiff(ordem$funcao, paginas)
if(length(semPagina) > 0L){
  warning("Sem pagina em referencia/funcoes: ", paste(semPagina, collapse = ", "), call. = FALSE)
}
ordem <- ordem[ordem$funcao %in% paginas, , drop = FALSE]
foraCsv <- setdiff(paginas, ordem$funcao)
if(length(foraCsv) > 0L){
  warning("Fora de referencia/ordem-pipeline.csv: ", paste(foraCsv, collapse = ", "), call. = FALSE)
  ordem <- rbind(ordem, data.frame(grupo = "Fora do pipeline", funcao = sort(foraCsv)))
}

# Titulo e corpo de cada pagina gerada
paginaLinhas <- lapply(ordem$funcao, function(funcao){
  readLines(file.path(funcoesDir, paste0(funcao, ".qmd")), encoding = "UTF-8")
})
ordem$titulo <- vapply(paginaLinhas, function(linhas){
  valor <- sub("^subtitle:\\s*", "", grep("^subtitle:", linhas, value = TRUE)[1L])
  gsub('\\\\"', '"', sub('^"(.*)"$', "\\1", valor))
}, character(1L))

# Blocos mermaid precisam de eval true, pois o livro usa execute eval false; o titulo
# YAML vira cabecalho sem numero, como nas demais paginas da referencia
invisible(lapply(seq_along(ordem$funcao), function(i){
  linhas <- paginaLinhas[[i]]
  posMermaid <- which(linhas == "```{mermaid}")
  linhas <- unlist(lapply(seq_along(linhas), function(k){
    if(k %in% posMermaid) c(linhas[k], "%%| eval: true", "%%| echo: false") else linhas[k]
  }))
  fimYaml <- which(linhas == "---")[2L]
  posTitulo <- grep('^title: "', linhas[seq_len(fimYaml)])
  if(length(posTitulo) == 1L){
    titulo <- sub('^title: "(.*)"$', "\\1", linhas[posTitulo])
    linhas <- append(linhas[-posTitulo], c("", paste0("# ", titulo, " {.unnumbered}")), after = fimYaml - 1L)
  }
  writeLines(enc2utf8(linhas), file.path(funcoesDir, paste0(ordem$funcao[i], ".qmd")), useBytes = TRUE)
}))

# Capitulos da referencia no _quarto.yml, entre os marcadores
quartoYml <- readLines("_quarto.yml", encoding = "UTF-8")
posInicio <- which(trimws(quartoYml) == marcadorInicio)
posFim <- which(trimws(quartoYml) == marcadorFim)
if(length(posInicio) != 1L || length(posFim) != 1L || posFim < posInicio){
  stop("Marcadores da lista de funcoes nao encontrados no _quarto.yml")
}
recuo <- sub("#.*$", "", quartoYml[posInicio])
quartoYml <- c(
  quartoYml[seq_len(posInicio)],
  paste0(recuo, "- ", funcoesDir, "/", ordem$funcao, ".qmd"),
  quartoYml[posFim:length(quartoYml)]
)
writeLines(enc2utf8(quartoYml), "_quarto.yml", useBytes = TRUE)

# Indice da referencia: uma tabela por grupo, na ordem do pipeline
indice <- c(avisoGerado, unlist(lapply(unique(ordem$grupo), function(grupo){
  bloco <- ordem[ordem$grupo == grupo, , drop = FALSE]
  c("", paste0("## ", grupo), "", "| Função | Descrição |", "|---|---|",
    paste0("| [", bloco$funcao, "](funcoes/", bloco$funcao, ".qmd) | ",
           gsub("|", "\\|", bloco$titulo, fixed = TRUE), " |"))
})))
writeLines(enc2utf8(indice), file.path("referencia", "_indice-funcoes.qmd"), useBytes = TRUE)

# Versao para o PDF: cada pagina vira uma secao, sem o cabecalho YAML
pdf <- c(avisoGerado, unlist(lapply(ordem$funcao, function(funcao){
  linhas <- readLines(file.path(funcoesDir, paste0(funcao, ".qmd")), encoding = "UTF-8")
  corpo <- linhas[(which(linhas == "---")[2L] + 1L):length(linhas)]
  corpo <- corpo[!grepl("^# .*\\{\\.unnumbered\\}$", corpo) & !grepl("^\\[!\\[", corpo)]
  corpo <- sub("^## ", "### ", corpo)
  corpo <- gsub("\\]\\(([A-Za-z0-9_.]+)\\.qmd\\)", "](#fn-\\1)", corpo)
  corpo <- gsub("](figures/", "](referencia/funcoes/figures/", corpo, fixed = TRUE)
  c("", paste0("## ", funcao, " {#fn-", funcao, " .unnumbered}"), "",
    paste0("*", ordem$titulo[ordem$funcao == funcao], "*"), corpo)
})))
writeLines(enc2utf8(pdf), "_referencia-pdf.qmd", useBytes = TRUE)

message("Referência de funções atualizada: ", nrow(ordem), " funções.")
