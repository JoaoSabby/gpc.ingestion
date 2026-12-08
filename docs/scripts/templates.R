#' @title Gerar a referência dos templates SQL do Tech Guide
#'
#' @description
#' Gera `referencia/_templates.qmd`, com uma seção por template SQL do gpc.ingestion,
#' a partir do cabeçalho roxy2 de cada arquivo e do próprio SQL.
#'
#' @details
#' Executado a partir da pasta `docs/` (por `build.R` ou `Rscript scripts/templates.R`).
#' Lê os arquivos `*.sql.template` de `../gpc.templates/`. De cada cabeçalho, entre `/*` e
#' `*/`, usa `@title`, `@description`, `@details` e `@references`; o `@author` fica de fora,
#' pois os autores estão na página Equipes. O SQL após o cabeçalho entra como bloco de
#' código. O script `../instalacao/oracle_create_DI_LOAD_TABLES.sql` vai, como bloco de código,
#' para `referencia/_instalacao.qmd`. Os templates são agrupados pelo motor (`duckdb_*` e `oracle_*`) e ordenados pelo
#' nome. A página `referencia/templates.qmd` inclui o arquivo gerado, usado também no PDF.
#'
#' @references
#' Quarto. Includes. \url{https://quarto.org/docs/authoring/includes.html}
#'
#' @md
#'
#' @author
#' {{< include /docs/authors.qmd >}}

# Garante leitura e gravacao em UTF-8
if(!isTRUE(l10n_info()[["UTF-8"]])){
  invisible(Sys.setlocale("LC_CTYPE", "C.UTF-8"))
}

# Arquivos de entrada e de saida
templateFiles <- sort(list.files(file.path("..", "gpc.templates"), pattern = "\\.sql\\.template$",
                                 full.names = TRUE))
saidaPath <- file.path("referencia", "_templates.qmd")
if(length(templateFiles) == 0L){
  stop("Nenhum template encontrado em ../gpc.templates")
}

# Secao de um template: cabecalho roxy2 convertido em texto e SQL em bloco de codigo
secoes <- lapply(templateFiles, function(templateFile){
  linhas <- readLines(templateFile, encoding = "UTF-8")
  fimCabecalho <- which(linhas == "*/")[1L]
  cabecalho <- sub("^#' ?", "", linhas[2:(fimCabecalho - 1L)])
  sqlCorpo <- linhas[(fimCabecalho + 1L):length(linhas)]
  nome <- sub("\\.sql\\.template$", "", basename(templateFile))

  # Divide o cabecalho pelas tags; cada tag fica com as linhas ate a proxima
  posTags <- grep("^@[a-z]+", cabecalho)
  tags <- sub("^@([a-z]+).*$", "\\1", cabecalho[posTags])
  blocos <- lapply(seq_along(posTags), function(k){
    fim <- if(k < length(posTags)) posTags[k + 1L] - 1L else length(cabecalho)
    texto <- c(sub("^@[a-z]+\\s*", "", cabecalho[posTags[k]]), cabecalho[seq_len(fim)][-seq_len(posTags[k])])
    trimws(paste(texto, collapse = "\n"), which = "both")
  })
  names(blocos) <- tags
  tagTexto <- vapply(c("title", "description", "details", "references"), function(tag){
    if(is.null(blocos[[tag]])) "" else blocos[[tag]]
  }, character(1L))

  # Referencias em Rd viram links Markdown
  referencias <- gsub("\\\\url\\{([^}]+)\\}", "<\\1>", tagTexto[["references"]])
  c(
    "", paste0("## `", nome, "` {#sec-tpl-", gsub("_", "-", tolower(nome)), "}"), "",
    paste0("*", gsub("_", "\\_", tagTexto[["title"]], fixed = TRUE), "*"), "",
    tagTexto[["description"]], "",
    tagTexto[["details"]], "",
    if(nzchar(referencias)) c("**Referências**", "", referencias, "") else character(0L),
    "```sql", sqlCorpo, "```"
  )
})

# Grupos por motor, na ordem do nome
nomes <- basename(templateFiles)
grupos <- list(
  "Templates DuckDB" = startsWith(nomes, "duckdb_"),
  "Templates Oracle" = startsWith(nomes, "oracle_")
)
saida <- c(
  "<!-- Gerado por scripts/templates.R a partir de ../gpc.templates. -->",
  unlist(lapply(names(grupos), function(grupo){
    c("", paste0("# ", grupo), unlist(secoes[grupos[[grupo]]]))
  }))
)
saida <- sub("^# (Templates .*)$", "## \\1", saida)
saida <- sub("^## (`[a-z_A-Z0-9]+`) (\\{#sec-tpl-.*\\})$", "### \\1 \\2", saida)
writeLines(enc2utf8(saida), saidaPath, useBytes = TRUE)
message("Referência de templates atualizada: ", length(templateFiles), " templates.")

# Script de instalacao das tabelas de controle, como bloco de codigo
ddlPath <- file.path("..", "instalacao", "oracle_create_DI_LOAD_TABLES.sql")
writeLines(enc2utf8(c(
  "<!-- Gerado por scripts/templates.R a partir de ../instalacao. -->", "",
  "```sql", readLines(ddlPath, encoding = "UTF-8"), "```"
)), file.path("referencia", "_instalacao.qmd"), useBytes = TRUE)
message("Script de instalação incluído na referência.")
