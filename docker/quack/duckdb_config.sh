#' @title Variáveis de ambiente do DuckDB no contêiner de teste
#'
#' @description
#' Versão de teste do `duckdb_config.sh` do servidor, que fica fora do repositório em
#' `/opt/hpc/scripts/duckdb/duckdb_config.sh`. Define as variáveis lidas por
#' `quack_server/duckdb_server_startup.sh` e `duckdb_server_startup.sql`, com os mesmos
#' caminhos e portas do servidor e recursos reduzidos para o contêiner.
#'
#' @details
#' Copiado pelo `docker/Dockerfile` para `/opt/hpc/scripts/duckdb/duckdb_config.sh`.
#' O token (`DUCKDB_QUACK_TOKEN`) é gravado em `DUCKDB_SECRET` pelo
#' `docker/quack/iniciar_ludu.sh`, a partir de `QUACK_SERVER_TOKEN`.
#'
#' @references
#' - DuckDB, Quack Remote Protocol: https://duckdb.org/docs/2.0/quack/overview
#'
#' @md
#'
#' @author
#' {{< include /authors/authors.qmd >}}

# Executavel do DuckDB (sempre a versao latest)
export DUCKDB_BIN="/opt/hpc/duckdb/latest/bin/duckdb"

# Pasta dos logs dos servidores
export DUCKDB_LOG="/soft/bdq/log/ufrgs/gpc.duckdb"

# Arquivo com a variavel DUCKDB_QUACK_TOKEN
export DUCKDB_SECRET="/opt/hpc/oracle/secrets.env"

# Pasta dos temporarios, uma subpasta por servidor
export DUCKDB_SPILL="/soft/bdq/data/ufrgs/gpc.duckdb/spill"

# Configuracao de inicializacao dos servidores qk e im
export DUCKDB_SERVER_STARTUP="/opt/hpc/scripts/duckdb/duckdb_server_startup.sql"

# Base nativa do DuckDB servida pelo servidor qk
export DUCKDB_QK_DATABASE="/soft/bdq/data/ufrgs/gpc.duckdb/analytics.duckdb/duckdb"

# Porta do servidor qk
export DUCKDB_QK_PORT="9494"

# Threads, memoria e temporarios do servidor qk (reduzidos para o conteiner)
export DUCKDB_QK_THREADS="2"
export DUCKDB_QK_MEMORY_LIMIT="2GB"
export DUCKDB_QK_SPILL_LIMIT="10GB"

# Afinidade NUMA do servidor qk (vazio: sem numactl)
export DUCKDB_QK_NUMA=""

# Porta do servidor im
export DUCKDB_IM_PORT="9696"

# Threads, memoria e temporarios do servidor im (reduzidos para o conteiner)
export DUCKDB_IM_THREADS="2"
export DUCKDB_IM_MEMORY_LIMIT="2GB"
export DUCKDB_IM_SPILL_LIMIT="10GB"

# Afinidade NUMA do servidor im (vazio: sem numactl)
export DUCKDB_IM_NUMA=""
