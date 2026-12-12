
# Pacotes e funcoes do projeto
library(targets)
tar_source("_Setup.R")

# Opcoes do targets: pacotes nos workers, paralelismo pelo crew entre os nos independentes ate o
# limite do config.yaml, parada no primeiro erro (o evento falho e retomado) e dados lidos e gravados
# pelos proprios workers
tar_option_set(
  packages = pipelinePackages,
  controller = crew_controller_local(
    name = "ingestion",
    workers = ConfigGet("ingestion_workers"),
    seconds_idle = 30
  ),
  error = "stop",
  memory = "transient",
  garbage_collection = TRUE,
  storage = "worker",
  retrieval = "worker"
)

# Pipeline de um evento: uma tabela em um mes, com store proprio
BuildPipeline()
####
## Fim
#
