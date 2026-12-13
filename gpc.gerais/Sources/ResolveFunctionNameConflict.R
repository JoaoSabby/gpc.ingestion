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
