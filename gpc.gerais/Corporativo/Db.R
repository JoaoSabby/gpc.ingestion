#' @title Ler Tabela do Oracle ou do DuckDB como Tabela Preguiçosa do dbplyr
#'
#' @usage
#' Db(
#'   tableName,
#'   schemaName = NULL,
#'   useDataMax = FALSE,
#'   percAmostra = 100L,
#'   exibirTabela = TRUE,
#'   exibirHints = TRUE,
#'   hintsON = FALSE,
#'   hintPARALLEL = 2L,
#'   hintUSE_HASH = NA,
#'   hintCACHE = NA,
#'   hintFULL = FALSE,
#'   hintRESULT_CACHE = NA,
#'   hintMONITOR = NA,
#'   hintDYNAMIC_SAMPLING = NA,
#'   hintGATHER_PLAN_STATISTICS = NA,
#'   hintNO_INDEX = FALSE,
#'   hintINDEX_FFS = FALSE,
#'   hintPQ_DISTRIBUTE = FALSE,
#'   hintLEADING = FALSE,
#'   hintsAdditional = FALSE
#' )
#'
#' @description
#' Devolve uma tabela preguiçosa do \pkg{dbplyr} (`tbl_lazy`) sobre uma tabela do Oracle
#' Database 19c, lida pelo ROracle, ou sobre uma tabela de um catálogo anexado ao DuckDB.
#' O próprio nome informado decide o destino: nome com ponto aponta para o DuckDB; nome
#' sem ponto aponta para o Oracle. Nenhuma linha é lida até o `collect()`.
#'
#' @details
#' **Roteamento pelo nome.** O texto é separado no primeiro ponto. O trecho antes
#' do ponto é o catálogo do DuckDB e o trecho depois é a tabela; o schema é sempre
#' `main`.
#'
#' | Nome informado | Destino                                   |
#' |----------------|-------------------------------------------|
#' | `"dk.X"`       | `dk.main.X`, pela `DuckdbConnection()`    |
#' | `"im.X"`       | `im.main.X`, pela `DuckdbConnection()`    |
#' | `".X"`         | `memory.main.X`, o DuckDB local           |
#' | `"X"`          | Oracle, pela `ConexaoDB()` (ROracle)      |
#'
#' Não há lista fixa de catálogos: vale qualquer catálogo presente em
#' `duckdb_databases()` no momento da chamada. Nome com ponto cujo catálogo não está
#' anexado, ou sem tabela depois do ponto (`"dk."`), emite um aviso (`cli_warn`) e segue
#' pelo Oracle, que é o caminho padrão. No ramo do DuckDB, `schemaName`, a amostra e os
#' hints não se aplicam.
#'
#' **Ramo do Oracle.** O nome é convertido para maiúsculas e resolvido nos metadados
#' `metadadosDatabase$NomesTabelas`, pelo prefixo, pelo nome curto ou pelo nome físico;
#' nome desconhecido segue como informado, com prefixo `???`. Com `percAmostra` diferente
#' de 100, lê a tabela `AMOSTRA_<percAmostra>_<TABELA>`. Com `schemaName`, a tabela é
#' qualificada pelo schema (por exemplo, `SYS.USER_TABLES`).
#'
#' Com `hintsON = TRUE` ou `hintsAdditional`, a leitura vira uma visão em linha
#' `(SELECT /*+ <hints> */ * FROM <SCHEMA.TABELA> <TABELA>)`. O alias com o nome da
#' tabela mantém válidos os hints que a referenciam (`PARALLEL`, `FULL`, `NO_INDEX`,
#' `INDEX_FFS`) mesmo quando há schema. Sem hints, a leitura usa o nome da tabela ou
#' `Id(schema, table)`.
#'
#' Se a criação do cursor falha, a função remove `conexaoDB` do ambiente global e
#' tenta uma única vez com uma conexão nova. A segunda falha é repassada ao chamador.
#'
#' ::: {.callout-note}
#' **ROracle como padrão:** a leitura do Oracle fica no ROracle para que o SQL gerado
#' pelo \pkg{dbplyr} possa ser inspecionado com `show_query()`.
#' :::
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(Db, code = FALSE), "Db")`
#'
#' @section Efeitos Colaterais:
#' Com `exibirTabela = TRUE`, imprime no console o nome lido e, entre colchetes, o
#' catálogo do DuckDB ou o prefixo do Oracle; com `exibirHints = TRUE` e
#' `hintsON = TRUE`, imprime também os hints. Com `parSys$DbLog = TRUE`, registra
#' a tabela do Oracle pela `Log()`. Pode recriar a conexão global `conexaoDB`.
#'
#' @param tableName Texto de comprimento 1. Nome da tabela. Com ponto,
#'   `<catalogo>.<tabela>` do DuckDB (catálogo vazio = DuckDB local); sem ponto,
#'   nome físico, nome curto ou prefixo cadastrado da tabela do Oracle.
#' @param schemaName Texto de comprimento 1 ou `NULL` (padrão). Schema do Oracle, por
#'   exemplo `"SYS"` para as visões `USER_*`. Ignorado no ramo do DuckDB.
#' @param useDataMax Lógico (padrão `FALSE`). Mantido na assinatura; não é usado
#'   no corpo atual da função.
#' @param percAmostra Inteiro de 1 a 100 (padrão `100L`). Diferente de 100, lê a
#'   tabela de amostra `AMOSTRA_<percAmostra>_<TABELA>` no Oracle.
#' @param exibirTabela Lógico (padrão `TRUE`). Imprime no console o nome da tabela lida.
#' @param exibirHints Lógico (padrão `TRUE`). Imprime os hints, quando `hintsON = TRUE`.
#' @param hintsON Lógico (padrão `FALSE`). Liga a montagem dos hints a partir dos
#'   argumentos `hint*`.
#' @param hintPARALLEL `TRUE`, inteiro ou `FALSE` (padrão `2L`). `TRUE` gera
#'   `PARALLEL(<TABELA>)` (Auto DOP); inteiro fixa o grau; `FALSE` gera `NO_PARALLEL`.
#' @param hintUSE_HASH Texto, `TRUE` ou `NA` (padrão). Texto gera `USE_HASH(<aliases>)`;
#'   `TRUE` desliga nested loops, sort merge e planos adaptativos por `OPT_PARAM`.
#' @param hintCACHE Lógico ou `NA` (padrão). `TRUE` gera `CACHE`; `FALSE`, `NO_CACHE`.
#' @param hintFULL Lógico (padrão `FALSE`). `TRUE` gera `FULL(<TABELA>)`.
#' @param hintRESULT_CACHE Lógico ou `NA` (padrão). `TRUE` gera `RESULT_CACHE`; `FALSE`,
#'   `NO_RESULT_CACHE`.
#' @param hintMONITOR Lógico ou `NA` (padrão). `TRUE` gera `MONITOR`; `FALSE`,
#'   `NO_MONITOR`.
#' @param hintDYNAMIC_SAMPLING Lógico, numérico ou `NA` (padrão). `TRUE` gera
#'   `DYNAMIC_SAMPLING(11)`; `FALSE`, `DYNAMIC_SAMPLING(0)`; número, o nível informado.
#' @param hintGATHER_PLAN_STATISTICS Lógico ou `NA` (padrão). `TRUE` gera
#'   `GATHER_PLAN_STATISTICS`; `FALSE`, `NO_GATHER_PLAN_STATISTICS`.
#' @param hintNO_INDEX Texto ou `FALSE` (padrão). Cada índice gera
#'   `NO_INDEX(<TABELA> <indice>)`.
#' @param hintINDEX_FFS Texto ou `FALSE` (padrão). Cada índice gera
#'   `INDEX_FFS(<TABELA> <indice>)`.
#' @param hintPQ_DISTRIBUTE Texto ou `FALSE` (padrão). Cada elemento gera
#'   `PQ_DISTRIBUTE(<elemento>)`, por exemplo `"TABELA NONE BROADCAST"`.
#' @param hintLEADING Texto ou `FALSE` (padrão). Gera `LEADING(<aliases>)` na ordem do
#'   vetor.
#' @param hintsAdditional Texto ou `FALSE` (padrão). Hints acrescentados como informados,
#'   mesmo com `hintsON = FALSE`.
#'
#' @return Objeto `tbl_lazy` do \pkg{dbplyr}: `tbl_duckdb_connection` no ramo do DuckDB ou
#'   `tbl_OraConnection` no ramo do Oracle. A consulta só é executada no `collect()`,
#'   `DbCollect()` ou `DbPull()`.
#'
#' @seealso \code{\link[dplyr]{tbl}}, \code{\link[DBI]{Id}}, \code{\link[dbplyr]{sql}},
#'   `DbCollect()`, `DbPull()`, `DuckdbConnection()`, `ConexaoDB()`
#'
#' @references
#' Oracle Database SQL Language Reference 19c: Comments and Hints.
#' \url{https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/Comments.html}
#'
#' Oracle Database SQL Tuning Guide 19c: Influencing the Optimizer.
#' \url{https://docs.oracle.com/en/database/oracle/oracle-database/19/tgsql/influencing-the-optimizer.html}
#'
#' DuckDB: Attach and Detach (catálogos anexados) e `duckdb_databases()`.
#' \url{https://duckdb.org/docs/stable/sql/statements/attach}
#'
#' dbplyr: tabelas remotas e `Id()` com catálogo e schema.
#' \url{https://dbplyr.tidyverse.org/reference/tbl.src_dbi.html}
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
#' # Tabelas do DuckDB: catálogo dk, catálogo im e DuckDB local
#' Db("dk.ML_SCORE")
#' Db("im.CT_CONFIG_STORE")
#' Db(".TABELA_LOCAL")
#'
#' # Oracle com hints
#' Db(
#'   tableName = "DI_INGEST_AUDIT",
#'   hintsON = TRUE,
#'   hintPARALLEL = 4L,
#'   hintFULL = TRUE
#' )
#' }
#'
#' @export
Db <- function(
    tableName,
    schemaName = NULL,
    useDataMax = FALSE,
    percAmostra = 100L,
    exibirTabela = TRUE,
    exibirHints = TRUE,
    hintsON = FALSE,
    hintPARALLEL = 2L,
    hintUSE_HASH = NA,
    hintCACHE = NA,
    hintFULL = FALSE,
    hintRESULT_CACHE = NA,
    hintMONITOR = NA,
    hintDYNAMIC_SAMPLING = NA,
    hintGATHER_PLAN_STATISTICS = NA,
    hintNO_INDEX = FALSE,
    hintINDEX_FFS = FALSE,
    hintPQ_DISTRIBUTE = FALSE,
    hintLEADING = FALSE,
    hintsAdditional = FALSE
){

  ## Nome com ponto: tabela do DuckDB, catalogo antes do primeiro ponto e schema sempre main;
  ## catalogo vazio (".X") e o DuckDB local
  if(grepl(pattern = ".", x = tableName, fixed = TRUE)){

    # Catalogo antes do primeiro ponto
    catalogName <- sub(
      pattern = "\\..*$",
      replacement = "",
      x = tableName
    )
    # Sem catalogo, o DuckDB local
    if(catalogName == ""){
      catalogName <- "memory"
    }
    # Tabela depois do primeiro ponto
    duckdbTableName <- sub(
      pattern = "^[^.]*\\.",
      replacement = "",
      x = tableName
    )
    # Catalogos anexados ao DuckDB
    duckdbCatalogs <- DuckdbGetQuery("SELECT database_name FROM duckdb_databases()")$database_name

    ## Catalogo anexado e tabela informada: le a tabela preguicosa do DuckDB
    if((catalogName %in% duckdbCatalogs) && (duckdbTableName != "")){

      # Catalogo, schema main e tabela
      tableId <- Id(
        catalog = catalogName,
        schema = "main",
        table = duckdbTableName
      )
      # Tabela preguicosa do dbplyr
      duckdbTable <- tbl(
        src = DuckdbConnection(),
        from = tableId
      )

      # Exibe o nome da tabela com o catalogo
      if(exibirTabela){
        corTabela <- make_style("#3ba1f5")
        cat(corTabela(glue("  ╰─ {style_underline(duckdbTableName)} [{catalogName}]")), "\n", sep = "")
      }

      # Retorna a tabela preguicosa do dbplyr
      return(duckdbTable)
    }

    # Nome invalido para o DuckDB segue para o Oracle
    cli_warn("O nome {.val {tableName}} não aponta para uma tabela do DuckDB; a leitura segue pelo Oracle.")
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

  # Tabela de origem com o schema, quando informado
  tabelaOrigem <- tabela
  if(!is.null(schemaName)){
    tabelaOrigem <- paste0(toupper(schemaName), ".", tabela)
  }

  # Inicializa lista primaria alocando memoria para formatacao de injecao do CBO
  listaHints <- character(0L)

  # Se utiliza hints
  if(hintsON){

    # Injeta a diretiva de monitoria de execucao voltada a diagnosticos com DBMS_XPLAN
    if(isTRUE(hintGATHER_PLAN_STATISTICS)){
      listaHints <- c(listaHints, "GATHER_PLAN_STATISTICS")
    } else if(isFALSE(hintGATHER_PLAN_STATISTICS)){
      listaHints <- c(listaHints, "NO_GATHER_PLAN_STATISTICS")
    }

    # Ativa a busca por blocos pre-formatados de memoria
    if(isTRUE(hintRESULT_CACHE)){
      listaHints <- c(listaHints, "RESULT_CACHE")
    } else if(isFALSE(hintRESULT_CACHE)){
      listaHints <- c(listaHints, "NO_RESULT_CACHE")
    }

    # Ativa a gravacao de monitoramento e geracao de estatisticas de uso para ganho de desempenho
    if(isTRUE(hintMONITOR)){
      listaHints <- c(listaHints, "MONITOR")
    } else if(isFALSE(hintMONITOR)){
      listaHints <- c(listaHints, "NO_MONITOR")
    }

    # Aciona o recurso de amostragem dinamica automatica na fase de compilacao (Hard Parse)
    if(isTRUE(hintDYNAMIC_SAMPLING)){
      listaHints <- c(listaHints, "DYNAMIC_SAMPLING(11)")
    } else if(isFALSE(hintDYNAMIC_SAMPLING)){
      listaHints <- c(listaHints, glue::glue("DYNAMIC_SAMPLING(0)"))
    } else if(is.numeric(hintDYNAMIC_SAMPLING)){
      listaHints <- c(listaHints, glue::glue("DYNAMIC_SAMPLING({hintDYNAMIC_SAMPLING})"))
    }

    # Avalia ativacao multi-thread para alocacao passiva (AUTO) ou restritiva numerica
    if(!isFALSE(hintPARALLEL)){
      if(isTRUE(hintPARALLEL)){
        listaHints <- c(listaHints, glue::glue("PARALLEL({tabela})"))
      } else if(is.numeric(hintPARALLEL)){
        listaHints <- c(listaHints, glue::glue("PARALLEL({tabela}, {as.integer(hintPARALLEL)})"))
      }
    } else if(isFALSE(hintPARALLEL)){
      listaHints <- c(listaHints, "NO_PARALLEL")
    }

    # Estabelece varredura direta via Full Table Scan inutilizando blocos B-Tree nativos
    if(isTRUE(hintFULL)){
      listaHints <- c(listaHints, glue::glue("FULL({tabela})"))
    }

    # Aplica vetorizacao de mascaramento em chaves propensas a loop mecanico aleatorio
    if(!isFALSE(hintNO_INDEX) && is.character(hintNO_INDEX)){
      for(indiceAtual in hintNO_INDEX){
        listaHints <- c(listaHints, glue::glue("NO_INDEX({tabela} {indiceAtual})"))
      }
    }

    # Forca o escaneamento exclusivo sobre arborescencia colunar do bloco de indicacao
    if(isTRUE(hintCACHE)){
      listaHints <- c(listaHints, "CACHE")
    } else if(isFALSE(hintCACHE)){
      listaHints <- c(listaHints, "NO_CACHE")
    }

    # Forca o escaneamento exclusivo sobre arborescencia colunar do bloco de indicacao
    if(!isFALSE(hintINDEX_FFS) && is.character(hintINDEX_FFS)){
      for(indiceFfsAtual in hintINDEX_FFS){
        listaHints <- c(listaHints, glue::glue("INDEX_FFS({tabela} {indiceFfsAtual})"))
      }
    }

    # Traciona as tabelas alvo vinculadas no vetor para operacao fisica de paralelismo hash
    if(!isFALSE(hintUSE_HASH)){
      if(is.character(hintUSE_HASH)){
        listaHints <- c(listaHints, glue::glue("USE_HASH({paste0(hintUSE_HASH, collapse = ",")})"))
      } else if(isTRUE(hintUSE_HASH)){
        listaHints <- c(listaHints, glue::glue("OPT_PARAM('_optimizer_use_nested_loops' 'false')"))
        listaHints <- c(listaHints, glue::glue("OPT_PARAM('_optimizer_sortmerge_join_enabled' 'false')"))
        listaHints <- c(listaHints, glue::glue("OPT_PARAM('optimizer_adaptive_plans' 'false')"))
      }
    }

    # Submete iteracao de rotas logicas para interconectividade de arquitetura de cluster
    if(!isFALSE(hintPQ_DISTRIBUTE) && is.character(hintPQ_DISTRIBUTE)){
      for(distribuicaoAtual in hintPQ_DISTRIBUTE){
        listaHints <- c(listaHints, glue::glue("PQ_DISTRIBUTE({distribuicaoAtual})"))
      }
    }

    # Anula metodos telemetricos do banco de dados e determina forca direcional de joins
    if(!isFALSE(hintLEADING) && is.character(hintLEADING)){
      tabelasLeading <- paste(hintLEADING, collapse = " ")
      listaHints <- c(listaHints, glue::glue("LEADING({tabelasLeading})"))
    }
  }

  # Hints adicionais
  if(!isFALSE(hintsAdditional) && is.character(hintsAdditional)){
    listaHints <- c(listaHints, hintsAdditional)
  }

  # Executa aglutinacao e validacao das diretivas alocando sub-view para motor dbplyr;
  # o alias com o nome da tabela mantem os hints validos quando ha schema
  if(length(listaHints) > 0){
    blocoHints <- paste(listaHints, collapse = " ")
    comandoOrigem <- dplyr::sql(as.character(glue::glue("(SELECT /*+ {blocoHints} */ * FROM {tabelaOrigem} {tabela})")))
  } else if(!is.null(schemaName)){
    blocoHints <- ""
    comandoOrigem <- Id(
      schema = toupper(schemaName),
      table = tabela
    )
  } else {
    blocoHints <- ""
    comandoOrigem <- tabela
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

  if(exibirTabela){

    corTabela <- make_style("#3ba1f5")
    corSeta   <- make_style("#66a2d4")
    corHints  <- make_style("#66a2d4")
    iconeTabela <- "╰─"

    # Exibe o nome da tabela
    cat(corTabela(glue("  {iconeTabela} {style_underline(tabelaOrigem)} [{prefixo}]")), "\n", sep = "")

    # Exibe os hints
    if(isTRUE(exibirHints) && isTRUE(hintsON)){
      cat("     ", corSeta("╰─"), " ", corHints(style_italic(blocoHints)), "\n", sep = "")
    }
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
