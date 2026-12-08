#!/usr/bin/env bash
#' @title Inicialização do contêiner de processamento de teste
#'
#' @description
#' Inicia os dois servidores quack de teste (`im` e `dk`), espera que respondam e executa
#' o comando do contêiner.
#'
#' @details
#' Ponto de entrada da imagem de `docker/Dockerfile`.
#'
#' 1. Inicia o servidor do catálogo `im` (em memória) na porta 9494.
#' 1. Inicia o servidor do catálogo `dk` (arquivo `/soft/bdq/quack/dk.duckdb`) na porta
#'     9495.
#' 1. Espera até 60 segundos que as duas portas aceitem conexão; sem resposta, encerra
#'     com erro e mostra o log do servidor.
#' 1. Executa o comando recebido (por padrão, `sleep infinity`).
#'
#' Os logs dos servidores ficam em `/soft/bdq/quack/<catalogo>.log`.
#'
#' @references
#' DuckDB quack extension. \url{https://github.com/duckdb/duckdb-quack}
#'
#' @md
#'
#' @author
#' {{< include /docs/authors.qmd >}}

set -euo pipefail

# Pasta dos arquivos e logs dos servidores quack
v_path_quack=/soft/bdq/quack

# Inicia um servidor quack em segundo plano
banri_start_quack_server() {
  local name_catalog=$1 n_port=$2 path_dbdir=$3
  QUACK_PORT="$n_port" QUACK_DBDIR="$path_dbdir" \
    nohup Rscript /opt/gi/quack_serve.R > "$v_path_quack/$name_catalog.log" 2>&1 &
}

# Espera a porta do servidor aceitar conexao
banri_wait_quack_server() {
  local name_catalog=$1 n_port=$2 n_try
  for n_try in $(seq 1 60); do
    if (exec 3<>"/dev/tcp/127.0.0.1/$n_port") 2>/dev/null; then
      echo "Servidor quack $name_catalog ativo na porta $n_port."
      return 0
    fi
    sleep 1
  done
  echo "Servidor quack $name_catalog sem resposta na porta $n_port." >&2
  cat "$v_path_quack/$name_catalog.log" >&2
  exit 1
}

# Servidores dos catalogos im e dk
mkdir -p "$v_path_quack"
banri_start_quack_server im 9494 ""
banri_start_quack_server dk 9495 "$v_path_quack/dk.duckdb"
banri_wait_quack_server im 9494
banri_wait_quack_server dk 9495

# Comando do conteiner
exec "$@"
