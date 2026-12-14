#' @title Script do pipeline targets de uma tabela em um mês
#'
#' @description
#' Define as opções do `targets` e o pipeline de uma tabela em um mês, montado pela
#' `BuildPipeline()`, executado pela `RunPipeline()` no store próprio da tabela e mês.
#'
#' @details
#' Opções definidas em `tar_option_set()`:
#'
#' 1. pacotes do processamento nos workers, sem os do painel;
#' 1. resultados em parquet com `zstd` nível 3 (`qs` com preset `high` quando
#'     necessário);
#' 1. parada no primeiro erro: a tabela falha e é reprocessada na próxima execução;
#' 1. memória transitória, coleta de lixo a cada nó, e dados lidos e gravados pelos
#'     próprios workers;
#' 1. paralelismo pelo `crew` entre os nós independentes, com `ingestion_workers` workers
#'     do `config.yaml` e um worker de reserva.
#'
#' O script é chamado pela `tar_make()` com o caminho completo
#' `/soft/bdq/link/ufrgs/gpc.ingestion/_targets.R`.
#'
#' @references
#' Landau, W. M. (2021). The targets R package. Journal of Open Source Software, 6(57),
#' 2959. https://doi.org/10.21105/joss.02959
#'
#' crew: A Distributed Worker Launcher Framework. https://wlandau.github.io/crew/
#'
#' @md
#'
#' @author
#' {{< include /authors/authors.qmd >}}

# Pacotes e funcoes do projeto
library(targets)
tar_source("/soft/bdq/link/ufrgs/gpc.ingestion/_Setup.R")

# Opcoes do targets: pacotes do processamento nos workers, sem os do painel; resultados em
# parquet com zstd; parada no primeiro erro (a tabela falha e e reprocessada na proxima
# execucao); dados lidos e gravados pelos proprios workers; paralelismo pelo crew entre os nos
# independentes ate o limite do config.yaml, com um worker de reserva
tar_option_set(
  packages = setdiff(
    p_loaded(),
    c("htmltools", "bslib", "reactable", "echarts4r", "httpuv", "callr")
  ),
  library = "/opt/hpc/R/library/latest/library",
  format = "parquet",
  error = "stop",
  memory = "transient",
  garbage_collection = 1L,
  resources = tar_resources(
    parquet = tar_resources_parquet(compression = "zstd", compression_level = 3L),
    qs = tar_resources_qs(preset = "high")
  ),
  storage = "worker",
  retrieval = "worker",
  controller = crew_controller_local(
    name = "ingestion",
    workers = ConfigGet("ingestion_workers"),
    seconds_idle = 30L,
    reset_globals = FALSE,
    backup = crew_controller_local(name = "ingestion_backup", workers = 1L)
  )
)

# Pipeline de uma tabela em um mes, com store proprio
BuildPipeline()

####
## Fim
#
