#' @title Execução da ingestão do gpc.ingestion
#'
#' @description
#' Ponto de entrada do projeto: carrega pacotes e funções pelo `_Setup.R` e executa a
#' carga do mês corrente pela `IngestCurrent()`.
#'
#' @details
#' Depois do `_Setup.R`, `global_entrace()` faz erros e avisos de qualquer função
#' guardarem a pilha de chamadas. Fica aqui, no nível superior, porque o R recusa o
#' registro com tratadores ativos, como no `_targets.R` e nos hooks do pipeline.
#'
#' A carga a partir do backup (`IngestBackup()`) fica comentada, para implementação
#' futura.
#'
#' Cada tabela qualificada com ZIP na entrada é processada por um pipeline `targets`
#' próprio, chamado pela `RunPipeline()`, e o resultado é gravado no Oracle
#' (`DI_INGEST_RUN`, `DI_INGEST_MANIFEST`, `DI_INGEST_AUDIT` e `DQ_PROFILE_COLUMN`).
#'
#' @references
#' Landau, W. M. (2021). The targets R package: a dynamic Make-like function-oriented
#' pipeline toolkit for reproducibility and high-performance computing. Journal of Open
#' Source Software, 6(57), 2959. https://doi.org/10.21105/joss.02959
#'
#' @md
#'
#' @author
#' {{< include /authors/authors.qmd >}}

# Pacotes e funcoes do projeto
source("_Setup.R")

# Erros e avisos de qualquer funcao passam a guardar a pilha de chamadas; so no nivel
# superior, pois o R recusa o registro com tratadores ativos, como no _targets.R
global_entrace()

# Carga do mes corrente: todas as tabelas qualificadas com ZIP na entrada
IngestCurrent()

# Carga a partir do backup: implementacao futura
# IngestBackup()
####
## Fim
#
