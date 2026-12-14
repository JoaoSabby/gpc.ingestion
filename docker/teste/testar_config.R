#' @title Teste das funções de configuração
#'
#' @description
#' Testa as funções `Config*` no armazenamento definido em `R_DB_KEY_VALUE` (`duckdb`,
#' padrão, ou `valkey`).
#'
#' @details
#' Qualquer aviso vira erro, pois as funções `Config*` não podem emitir aviso. Os casos
#' cobrem vetores primitivos com `NA` e `NaN`, vetor vazio, objetos serializados,
#' regravação, normalização do nome para snake_case, nome inválido, chave em branco,
#' chave inexistente, `ConfigSet()` com `NULL`, `ConfigDel()`, `ConfigLoad()`,
#' `ConfigList()`, `ConfigReset()` e ferramenta desconhecida.
#'
#' @references
#' Valkey Documentation. https://valkey.io/docs/
#'
#' DuckDB Foundation. DuckDB Documentation. https://duckdb.org/docs/
#'
#' @md
#'
#' @author
#' {{< include /authors/authors.qmd >}}

# Pacotes e funcoes do projeto
source("_Setup.R")

# Qualquer aviso vira erro: as funcoes Config* nao podem emitir aviso
options(warn = 2)

# Ferramenta do armazenamento definida em R_DB_KEY_VALUE (duckdb ou valkey); padrao duckdb
if(!nzchar(Sys.getenv("R_DB_KEY_VALUE"))){
  Sys.setenv(R_DB_KEY_VALUE = "duckdb")
}

# Comeca com o armazenamento vazio
ConfigReset()
stopifnot(length(ConfigList()) == 0L)

# Vetores primitivos voltam iguais, inclusive NA e NaN
ConfigSet("teste_double", c(1 / 3, NA, NaN))
ConfigSet("teste_integer", c(1L, NA))
ConfigSet("teste_logical", c(TRUE, NA))
ConfigSet("teste_character", c("a'b", NA))
stopifnot(
  identical(ConfigGet("teste_double"), c(1 / 3, NA, NaN)),
  identical(ConfigGet("teste_integer"), c(1L, NA)),
  identical(ConfigGet("teste_logical"), c(TRUE, NA)),
  identical(ConfigGet("teste_character"), c("a'b", NA))
)

# Vetor vazio volta vazio, e nao NULL
ConfigSet("teste_vazio", character(0))
stopifnot(identical(ConfigGet("teste_vazio"), character(0)))

# Objetos com atributos ou estrutura voltam serializados
ConfigSet("teste_lista", list(a = 1, b = as.Date("2026-12-01")))
ConfigSet("teste_tabela", tibble::tibble(x = 1:2))
stopifnot(
  identical(ConfigGet("teste_lista"), list(a = 1, b = as.Date("2026-12-01"))),
  identical(ConfigGet("teste_tabela"), tibble::tibble(x = 1:2))
)

# Gravar de novo substitui o valor da chave
ConfigSet("teste_double", 2)
stopifnot(identical(ConfigGet("teste_double"), 2))

# Nome normalizado para snake_case: "Teste Lista" e a mesma chave que teste_lista
stopifnot(identical(ConfigGet("Teste Lista"), ConfigGet("teste_lista")))

# Nome invalido: nao grava, nao aborta; Set e Del devolvem FALSE e Get devolve NULL
stopifnot(
  isFALSE(ConfigSet("ab", 1)),
  is.null(ConfigGet("ab")),
  is.null(ConfigGet(NA)),
  is.null(ConfigGet(c("teste_double", "outra"))),
  isFALSE(ConfigDel("1abc"))
)

# Chave em branco na gravacao aborta
isBlankAborted <- tryCatch(
  expr  = {
    ConfigSet("  ", 1)
    FALSE
  },
  error = \(conditionError) TRUE
)
stopifnot(isBlankAborted)

# Chave inexistente devolve NULL
stopifnot(is.null(ConfigGet("nunca_gravada")))

# Set com NULL nao grava: a chave deixa de existir
stopifnot(isTRUE(ConfigSet("teste_integer", NULL)))
stopifnot(is.null(ConfigGet("teste_integer")))

# Del apaga a chave: TRUE se existia, FALSE se nao existia
stopifnot(
  isTRUE(ConfigDel("teste_logical")),
  isFALSE(ConfigDel("teste_logical")),
  is.null(ConfigGet("teste_logical"))
)

# Load grava cada no do primeiro nivel da lista como chave; nome invalido e ignorado
ConfigLoad(
  configList = list(
    load_numero = 7,
    load_lista  = list(a = 1L, b = "x"),
    ab          = 1
  )
)
stopifnot(
  identical(ConfigGet("load_numero"), 7),
  identical(ConfigGet("load_lista"), list(a = 1L, b = "x")),
  is.null(ConfigGet("ab"))
)

# Lista com no sem nome aborta antes de gravar
isUnnamedAborted <- tryCatch(
  expr  = {
    ConfigLoad(list(load_antes = 1, 2))
    FALSE
  },
  error = \(conditionError) TRUE
)
stopifnot(isUnnamedAborted, is.null(ConfigGet("load_antes")))

# List devolve as chaves gravadas, nomeadas pela chave
stopifnot(setequal(
  names(ConfigList()),
  c("teste_double", "teste_character", "teste_vazio", "teste_lista", "teste_tabela",
    "load_numero", "load_lista")
))

# Reset apaga todas as chaves
ConfigReset()
stopifnot(
  is.null(ConfigGet("teste_double")),
  is.null(ConfigGet("load_numero")),
  length(ConfigList()) == 0L
)

# Ferramenta desconhecida em R_DB_KEY_VALUE aborta
toolKeyValue <- Sys.getenv("R_DB_KEY_VALUE")
Sys.setenv(R_DB_KEY_VALUE = "outra")
isToolAborted <- tryCatch(
  expr  = {
    ConfigList()
    FALSE
  },
  error = \(conditionError) TRUE
)
Sys.setenv(R_DB_KEY_VALUE = toolKeyValue)
stopifnot(isToolAborted)

message("TESTE CONFIG CONCLUIDO: todas as verificacoes passaram.")
####
## Fim
#
