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
