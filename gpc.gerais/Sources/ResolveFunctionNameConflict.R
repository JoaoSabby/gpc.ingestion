#' @title Resolução dos nomes repetidos entre pacotes
#'
#' @description
#' Fixa, com `conflicts_prefer()` do `conflicted`, a função preferida de cada nome
#' exportado por mais de um pacote carregado, para que as funções do projeto sejam
#' chamadas sem prefixo de pacote.
#'
#' @details
#' Executado pelo `_Setup.R` e pela `HookBeforeOperation()`, no processo de cada worker
#' antes de cada nó do pipeline. A lista é silenciosa (`.quiet = TRUE`).
#'
#' @references
#' conflicted: An Alternative Conflict Resolution Strategy. https://conflicted.r-lib.org/
#'
#' @md
#'
#' @author
#' {{< include /authors/authors.qmd >}}

# Resolve os nomes repetidos entre os pacotes carregados
conflicts_prefer(
  zip::unzip,
  zip::zip,
  dplyr::filter,
  dplyr::lag,
  dplyr::first,
  dplyr::last,
  dplyr::between,
  purrr::transpose,
  purrr::set_names,
  dplyr::sql,
  dplyr::ident,
  rlang::`:=`,
  lubridate::month,
  lubridate::year,
  lubridate::wday,
  lubridate::mday,
  lubridate::yday,
  lubridate::week,
  lubridate::isoweek,
  lubridate::quarter,
  lubridate::hour,
  lubridate::minute,
  lubridate::second,
  lubridate::setdiff,
  lubridate::intersect,
  lubridate::union,
  dplyr::setequal,
  base::`:`,
  base::is.double,
  base::match,
  base::rank,
  utils::hashtab,
  .quiet = TRUE
)

####
## Fim
#
