
# Pacotes e funcoes do projeto
source("_Setup.R")

# Contexto do evento informado pela RunPipeline
contextFile <- Sys.getenv("INGESTION_CONTEXT_FILE")

# Pipeline de uma tabela em um mes
BuildPipeline()
####
## Fim
#
