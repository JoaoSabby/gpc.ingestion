#' @title Executar no DuckDB o SQL de um template
#'
#' @usage
#' DuckdbExecuteTemplate(fileTemplate, tagsTemplate = NULL, quackCatalog = NULL, logger = TRUE)
#'
#' @description
#' Monta o comando SQL a partir de um arquivo de template, com ou sem tags, executa-o na
#' conexão ativa do DuckDB e devolve o número de linhas afetadas.
#'
#' @details
#' O template é lido da pasta definida na variável de ambiente `R_DIR_TEMPLATE`. A forma
#' de montar o SQL depende de `tagsTemplate`:
#'
#' | `tagsTemplate` | Montagem do SQL |
#' | --- | --- |
#' | `NULL` (padrão) | \code{\link{TemplateRead}}: o template é lido sem substituir tags |
#' | lista nomeada | \code{\link{TemplateRender}}: `{{tag}}` recebe o valor da tag |
#'
#' O comando é executado por \code{\link{DuckdbExecute}}, que usa `dbExecute()` na
#' conexão de \code{\link{DuckdbConnection}}.
#'
#' ::: {.callout-warning}
#' Os valores das tags entram no SQL como texto, sem parâmetros vinculados. Só devem
#' receber valores já validados, como a chave normalizada por
#' \code{\link{ConfigNormalizeName}}.
#' :::
#'
#' O erro do DuckDB na execução é capturado por \code{try_fetch()} e relançado por
#' \code{cli_abort()} com o template e o SQL renderizado (cortado em 1000 caracteres),
#' tendo o erro original como causa (\code{parent}).
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(DuckdbExecuteTemplate, code = FALSE), "DuckdbExecuteTemplate")`
#'
#' @param fileTemplate Texto escalar com o nome do template sem a extensão `.template`
#'   (ex.: `"duckdb_delete_CT_CONFIG_STORE.sql"`).
#' @param tagsTemplate Lista nomeada com o valor de cada tag do template, ou `NULL`
#'   (padrão) para template sem tags.
#'
#' @param quackCatalog Texto escalar com o catálogo Quack (ex.: `"dk"`) em que o comando
#'   roda inteiro no servidor, pela função `quack_query_by_name()`, ou `NULL` (padrão) para
#'   rodar no cliente. O Quack recusa no cliente o comando que lê e grava o mesmo catálogo
#'   ou que o lê duas vezes; no servidor, o prefixo `<catalogo>.` sai dos nomes.
#'
#' @param logger Lógico escalar. `TRUE` (padrão) registra o SQL e as linhas no log do
#'   pipeline, somente dentro de um pipeline `targets` em execução; `FALSE` não registra.
#'
#' @return Retorna invisivelmente (`invisible`) o número de linhas afetadas pelo comando,
#'   devolvido por `dbExecute()`.
#'
#' @seealso \code{\link{TemplateRead}}, \code{\link{TemplateRender}},
#'   \code{\link{DuckdbExecute}}, \code{\link{DuckdbConnection}},
#'   \code{\link[DBI]{dbExecute}}
#'
#' @references
#' DBI. Change database state (`dbExecute`).
#' \url{https://dbi.r-dbi.org/reference/dbExecute.html}
#'
#' glue: Interpreted String Literals. \url{https://glue.tidyverse.org/}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' DuckdbExecuteTemplate(
#'   fileTemplate = "duckdb_delete_CT_CONFIG_STORE.sql",
#'   tagsTemplate = list(tag_config_key = "meses_perfil")
#' )
#' DuckdbExecuteTemplate(
#'   fileTemplate = "duckdb_truncate_CT_CONFIG_STORE.sql"
#' )
#' }
#'
#' @export
DuckdbExecuteTemplate <- function(fileTemplate, tagsTemplate = NULL, quackCatalog = NULL, logger = TRUE){

  ## Monta o SQL a partir do template

  # Template sem tags e lido como esta
  querySQL <- TemplateRead(fileTemplate)

  # Template com tags tem os marcadores substituidos
  if(!is.null(tagsTemplate)){
    querySQL <- TemplateRender(
      fileTemplate = fileTemplate,
      tagsTemplate = tagsTemplate
    )
  }

  ## Envia o comando inteiro ao servidor Quack quando o catalogo e informado
  if(!is.null(quackCatalog)){

    # SQL no catalogo padrao do servidor, sem o prefixo do catalogo do cliente
    serverSQL <- str_remove_all(
      string = querySQL,
      pattern = paste0("\\b", quackCatalog, "\\.")
    )

    # Comando executado no servidor pela funcao quack_query_by_name do catalogo
    querySQL <- paste0(
      "FROM quack_query_by_name(",
      dbQuoteString(
        conn = DuckdbConnection(),
        x = c(quackCatalog, serverSQL)
      ) |>
        str_flatten(collapse = ", "),
      ")"
    )
  }

  ## Executa o SQL no DuckDB; o erro do banco volta com o template e o SQL
  affectedRows <- try_fetch(
    expr = DuckdbExecute(querySQL),
    error = function(duckdbError){

      # SQL cortado em 1000 caracteres para a mensagem
      sqlExcerpt <- str_trunc(
        string = querySQL,
        width = 1000L,
        ellipsis = " [cortado]"
      )

      # Interrompe com o template e o SQL, tendo o erro do banco como causa
      cli_abort(
        "Falha ao executar o SQL do template {.file {fileTemplate}} no DuckDB: {sqlExcerpt}",
        parent = duckdbError
      )
    }
  )

  ## Descarta o catalogo guardado pelo cliente, para enxergar as tabelas criadas no servidor
  if(!is.null(quackCatalog)){
    DuckdbClearCache()
  }

  ## Registra o SQL no log do pipeline
  if(logger){
    LoggerPipelineQuery(
      TEMPLATE = fileTemplate,
      SQL = querySQL,
      ROWS = affectedRows
    )
  }

  # Retorna o numero de linhas afetadas
  return(invisible(affectedRows))
}
####
## Fim
#
