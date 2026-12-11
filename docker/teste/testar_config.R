
# Pacotes e funcoes do projeto
source("_Setup.R")

# Qualquer aviso vira erro: as funcoes Config* nao podem emitir aviso
options(warn = 2)

# Comeca com o armazenamento vazio
ConfigReset()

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

# Objetos com atributos ou estrutura voltam serializados
ConfigSet("teste_lista", list(a = 1, b = as.Date("2026-12-01")))
ConfigSet("teste_tabela", tibble::tibble(x = 1:2))
stopifnot(
  identical(ConfigGet("teste_lista"), list(a = 1, b = as.Date("2026-12-01"))),
  identical(ConfigGet("teste_tabela"), tibble::tibble(x = 1:2))
)

# Nome normalizado para snake_case: "Teste Lista" e a mesma chave que teste_lista
stopifnot(identical(ConfigGet("Teste Lista"), ConfigGet("teste_lista")))

# Espaco de nomes separa chaves de mesmo nome
ConfigSet("teste_double", 2, configNamespace = "outro")
stopifnot(identical(ConfigGet("teste_double", configNamespace = "outro"), 2))

# Nome invalido: nao grava, nao aborta e devolve NULL
stopifnot(
  is.null(ConfigSet("ab", 1)),
  is.null(ConfigGet("ab")),
  is.null(ConfigGet(NA)),
  is.null(ConfigGet(c("teste_double", "outra"))),
  is.null(ConfigDel("1abc"))
)

# Chave inexistente devolve NULL
stopifnot(is.null(ConfigGet("nunca_gravada")))

# Set com NULL nao grava: a chave deixa de existir
ConfigSet("teste_integer", NULL)
stopifnot(is.null(ConfigGet("teste_integer")))

# Del apaga a chave
ConfigDel("teste_logical")
stopifnot(is.null(ConfigGet("teste_logical")))

# Load grava cada no do primeiro nivel da lista como chave; nome invalido e ignorado
ConfigLoad(
  configList = list(
    load_numero = 7,
    load_lista  = list(a = 1L, b = "x"),
    ab          = 1
  ),
  configNamespace = "carga"
)
stopifnot(
  identical(ConfigGet("load_numero", configNamespace = "carga"), 7),
  identical(ConfigGet("load_lista", configNamespace = "carga"), list(a = 1L, b = "x")),
  is.null(ConfigGet("ab", configNamespace = "carga"))
)

# Lista sem nomes nao grava nada e nao aborta
ConfigLoad(list(1, 2))

# Reset apaga todas as chaves de todos os espacos de nomes
ConfigReset()
stopifnot(
  is.null(ConfigGet("teste_double")),
  is.null(ConfigGet("teste_double", configNamespace = "outro")),
  is.null(ConfigGet("load_numero", configNamespace = "carga"))
)

message("TESTE CONFIG CONCLUIDO: todas as verificacoes passaram.")
####
## Fim
#
