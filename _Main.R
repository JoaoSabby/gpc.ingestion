
# Pacotes e funcoes do projeto
source("_Setup.R")

# Carga do mes corrente: todas as tabelas qualificadas com ZIP na entrada
IngestCurrent()

# Carga historica de uma tabela a partir do backup
# IngestBackup(tableName = "TABELA")

# Recarga justificada de um mes
# IngestBackup(
#   tableName = "TABELA",
#   dataReferencia = as.Date("2026-09-01"),
#   eventReason = "SOURCE_CORRECTED",
#   reasonText = "Arquivo reenviado pela origem"
# )
####
## Fim
#
