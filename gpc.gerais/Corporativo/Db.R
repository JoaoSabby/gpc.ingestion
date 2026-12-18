#' @title Ler Tabela do Oracle ou do DuckDB como Tabela Preguiçosa do dbplyr
#'
#' @usage
#' Db(
#'   tableName,
#'   schemaName = NULL,
#'   useDataMax = FALSE,
#'   percAmostra = 100L,
#'   exibirTabela = TRUE
#' )
#'
#' @description
#' Devolve uma tabela preguiçosa do \pkg{dbplyr} (`tbl_lazy`) sobre uma tabela do Oracle
#' Database 19c, lida pelo ROracle, ou sobre uma tabela de um catálogo anexado ao DuckDB.
#' O próprio nome informado decide o destino: nome com ponto aponta para o DuckDB; nome
#' sem ponto aponta para o Oracle. Nenhuma linha é lida até o `collect()`.
#'
#' @details
#' **Roteamento pelo nome.** O texto é separado nos pontos. Com duas partes, a primeira é
#' o catálogo do DuckDB, a segunda é a tabela e o schema é `main`. Com três partes, o
#' nome é `<catalogo>.<schema>.<tabela>`.
#'
#' | Nome informado        | Destino                                  |
#' |-----------------------|------------------------------------------|
#' | `"dk.X"`              | `dk.main.X`, pela `DuckdbConnection()`   |
#' | `"im.X"`              | `im.main.X`, pela `DuckdbConnection()`   |
#' | `".X"`                | `memory.main.X`, o DuckDB local          |
#' | `"dk.INGESTION.X"`    | `dk.INGESTION.X`, pela `DuckdbConnection()` |
#' | `"X"`                 | Oracle, pela `ConexaoDB()` (ROracle)     |
#'
#' Não há lista fixa de catálogos: vale qualquer catálogo presente em
#' `duckdb_databases()` no momento da chamada. Nome com ponto cujo catálogo não está
#' anexado, com mais de três partes ou com schema ou tabela vazios (`"dk."`) emite um
#' aviso (`cli_warn`) e segue pelo Oracle, que é o caminho padrão. No ramo do DuckDB,
#' `schemaName` e `percAmostra` não se aplicam.
#'
#' **Ramo do Oracle.** O nome é convertido para maiúsculas e resolvido nos metadados
#' `metadadosDatabase$NomesTabelas`, pelo prefixo, pelo nome curto ou pelo nome físico;
#' nome desconhecido segue como informado, com prefixo `???`. Com `percAmostra` diferente
#' de 100, lê a tabela `AMOSTRA_<percAmostra>_<TABELA>`. Com `schemaName`, a tabela é lida
#' por `Id(schema, table)` (por exemplo, `SYS.USER_TABLES`).
#'
#' Se a criação do cursor falha, a função remove `conexaoDB` do ambiente global e tenta
#' uma única vez com uma conexão nova. A segunda falha é repassada ao chamador.
#'
#' ::: {.callout-note}
#' **ROracle como padrão:** a leitura do Oracle fica no ROracle para que o SQL gerado
#' pelo \pkg{dbplyr} possa ser inspecionado com `show_query()`. Hints do Oracle entram
#' no fim da sequência do \pkg{dbplyr}, pela `DbHints()`.
#' :::
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(Db, code = FALSE), "Db")`
#'
#' @section Efeitos Colaterais:
#' Com `exibirTabela = TRUE`, imprime no console o nome lido e, entre colchetes, o
#' catálogo do DuckDB ou o prefixo do Oracle. Com `parSys$DbLog = TRUE`, registra a
#' tabela do Oracle pela `Log()`. Pode recriar a conexão global `conexaoDB`.
#'
#' @param tableName Texto de comprimento 1. Nome da tabela. Com ponto,
#'   `<catalogo>.<tabela>` ou `<catalogo>.<schema>.<tabela>` do DuckDB (catálogo vazio =
#'   DuckDB local); sem ponto, nome físico, nome curto ou prefixo cadastrado da tabela do
#'   Oracle.
#' @param schemaName Texto de comprimento 1 ou `NULL` (padrão). Schema do Oracle, por
#'   exemplo `"SYS"` para as visões `USER_*`. Ignorado no ramo do DuckDB.
#' @param useDataMax Lógico (padrão `FALSE`). Mantido na assinatura; não é usado
#'   no corpo atual da função.
#' @param percAmostra Inteiro de 1 a 100 (padrão `100L`). Diferente de 100, lê a
#'   tabela de amostra `AMOSTRA_<percAmostra>_<TABELA>` no Oracle.
#' @param exibirTabela Lógico (padrão `TRUE`). Imprime no console o nome da tabela lida.
#'
#' @return Objeto `tbl_lazy` do \pkg{dbplyr}: `tbl_duckdb_connection` no ramo do DuckDB ou
#'   `tbl_OraConnection` no ramo do Oracle. A consulta só é executada no `collect()`,
#'   `DbCollect()` ou `DbPull()`.
#'
#' @seealso \code{\link[dplyr]{tbl}}, \code{\link[DBI]{Id}}, `DbHints()`, `DbCollect()`,
#'   `DbPull()`, `DuckdbConnection()`, `ConexaoDB()`
#'
#' @references
#' DuckDB: Attach and Detach (catálogos anexados) e `duckdb_databases()`.
#' \url{https://duckdb.org/docs/stable/sql/statements/attach}
#'
#' dbplyr: tabelas remotas e `Id()` com catálogo e schema.
#' \url{https://dbplyr.tidyverse.org/reference/tbl.src_dbi.html}
#'
#' ROracle: interface DBI para o Oracle Database.
#' \url{https://cran.r-project.org/package=ROracle}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' # Tabela do Oracle pelo ROracle
#' Db("DI_INGEST_MANIFEST", exibirTabela = FALSE) |>
#'   filter(TABLE_CODE == "TST001") |>
#'   collect()
#'
#' # Visão do dicionário no schema SYS
#' Db(
#'   tableName = "USER_TABLES",
#'   schemaName = "SYS",
#'   exibirTabela = FALSE
#' )
#'
#' # Tabelas do DuckDB: catálogo dk, catálogo im, DuckDB local e schema próprio
#' Db("dk.ML_SCORE")
#' Db("im.CT_CONFIG_STORE")
#' Db(".TABELA_LOCAL")
#' Db("dk.INGESTION.TST_CONTA_TYPE")
#'
#' # Oracle com hints no fim da sequência
#' Db("DI_INGEST_AUDIT") |>
#'   filter(TABLE_CODE == "TST001") |>
#'   DbHints("PARALLEL(4)") |>
#'   collect()
#' }
#'
#' @export
Db <- function(
    tableName,
    schemaName = NULL,
    useDataMax = FALSE,
    percAmostra = 100L,
    exibirTabela = TRUE
){

  ## Nome com ponto: tabela do DuckDB em <catalogo>.<tabela> (schema main) ou
  ## <catalogo>.<schema>.<tabela>; catalogo vazio e o DuckDB local
  if(grepl(pattern = ".", x = tableName, fixed = TRUE)){

    # Partes do nome separadas pelos pontos
    nameParts <- stri_split_fixed(
      str = tableName,
      pattern = "."
    )[[1L]]

    # Com duas partes, o schema e main
    if(length(nameParts) == 2L){
      nameParts <- c(nameParts[1L], "main", nameParts[2L])
    }

    # Sem catalogo, o DuckDB local
    if(nameParts[1L] == ""){
      nameParts[1L] <- "memory"
    }

    # Catalogos anexados ao DuckDB
    duckdbCatalogs <- DuckdbGetQuery(
      "SELECT database_name FROM duckdb_databases()"
    )$database_name

    # Nome com catalogo, schema e tabela
    hasThreeParts <- (length(nameParts) == 3L)

    # Catalogo anexado ao DuckDB
    isAttachedCatalog <- (nameParts[1L] %in% duckdbCatalogs)

    # Schema e tabela informados
    hasSchemaTable <- all(nameParts[-1L] != "")

    ## Nome valido: le a tabela preguicosa do DuckDB
    if(hasThreeParts && isAttachedCatalog && hasSchemaTable){

      # Catalogo, schema e tabela
      tableId <- Id(
        catalog = nameParts[1L],
        schema = nameParts[2L],
        table = nameParts[3L]
      )

      # Tabela preguicosa do dbplyr
      duckdbTable <- tbl(
        src = DuckdbConnection(),
        from = tableId
      )

      # Exibe o nome da tabela com o catalogo
      if(exibirTabela){
        corTabela <- make_style("#3ba1f5")
        cat(
          corTabela(glue("  ╰─ {style_underline(tableName)} [{nameParts[1L]}]")),
          "\n",
          sep = ""
        )
      }

      # Retorna a tabela preguicosa do dbplyr
      return(duckdbTable)
    }

    # Nome invalido para o DuckDB segue para o Oracle
    cli_warn(
      "O nome {.val {tableName}} não aponta para o DuckDB; a leitura segue pelo Oracle."
    )
  }

  ## Nome sem ponto ou invalido: tabela do Oracle pelo ROracle

  # Ajusta padrao
  tabela <- toupper(tableName)

  # Filtra e extrai a denominacao oficial da tabela baseada em metadados de prefixo
  if(tolower(tabela) %in% metadadosDatabase$NomesTabelas$Prefixo){

    # Guarda o prefixo
    prefixo <- tabela

    # Busca o nome
    tabela <- metadadosDatabase$NomesTabelas |>
      dplyr::filter(Prefixo == tolower(tabela)) |>
      dplyr::pull(Nome)

    # Filtra a localizacao caso o padrao recebido seja explicitamente o nome da tabela
  } else if(tolower(tabela) %in% metadadosDatabase$NomesTabelas$Tabela){

    # Guarda o prefixo
    prefixo <- tolower(str_remove(tabela, "BIG"))

    # Busca o nome
    tabela <- metadadosDatabase$NomesTabelas |>
      dplyr::filter(Tabela == tolower(tabela)) |>
      dplyr::pull(Nome)

  } else if(tabela %in% metadadosDatabase$NomesTabelas$Nome){

    # Busca o nome
    prefixo <- metadadosDatabase$NomesTabelas |>
      dplyr::filter(Nome == tabela) |>
      dplyr::pull(Prefixo)
  } else {
    prefixo <- "???"
  }

  # Configura nomenclatura do objeto fisico focado na parcela de amostragem volumetrica
  if(percAmostra != 100){
    tabela <- glue::glue("AMOSTRA_{percAmostra}_{tabela}")
  }

  # Origem da leitura: o nome da tabela, ou o schema e a tabela quando ha schema
  tabelaOrigem <- tabela
  comandoOrigem <- tabela
  if(!is.null(schemaName)){
    tabelaOrigem <- paste0(toupper(schemaName), ".", tabela)
    comandoOrigem <- Id(
      schema = toupper(schemaName),
      table = tabela
    )
  }

  # Compila estrutura do pipe abstrato e lanca cursor de captura remota contra Oracle
  conexaoTabela <- try(
    expr = tbl(ConexaoDB(), comandoOrigem),
    silent = TRUE
  )

  # Redireciona instabilidade da conexao primario via descarregamento de global env
  if(inherits(conexaoTabela, "try-error")){
    suppressWarnings(rm(conexaoDB, envir = .GlobalEnv))
    conexaoTabela <- dplyr::tbl(ConexaoDB(), comandoOrigem)
  }

  # Exibe o nome da tabela com o prefixo
  if(exibirTabela){
    corTabela <- make_style("#3ba1f5")
    cat(corTabela(glue("  ╰─ {style_underline(tabelaOrigem)} [{prefixo}]")), "\n", sep = "")
  }

  # Trilha logs pre-configurados voltados para auditoria de acessos aos segmentos
  if(parSys$DbLog){
    Log("Tabela consultada: ", tabelaOrigem)
  }

  # Retorna query
  return(conexaoTabela)
}
####
## Fim
#
