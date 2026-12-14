#' @title Encerramento do servidor Valkey do projeto GPC no HPC
#'
#' @description
#' Encerra o servidor Valkey do projeto GPC, acessível só por Unix Domain Socket, sem
#' gravar os dados em disco. Executado linha a linha no terminal bash, sem `sudo`.
#'
#' @details
#' 1. Recebe a pasta do Valkey do projeto como primeiro argumento; no gpc.ingestion,
#'    `/soft/bdq/data/ufrgs/gpc.ingestion/Cache/valkey`.
#' 1. Envia `SHUTDOWN NOSAVE` pelo socket `run/valkey.sock`: os dados em memória são
#'    perdidos e o servidor remove o socket e o arquivo de PID.
#' 1. Espera até 10 s o fim do processo do PID e mostra `OK` ou `ERRO`; sem servidor ativo
#'    no socket, só informa.
#'
#' O servidor volta com `valkey_server_startup.sh`, que também encerra o servidor ativo
#' antes de iniciar.
#'
#' @references
#' - Valkey, SHUTDOWN: https://valkey.io/commands/shutdown/
#' - Valkey, Administration: https://valkey.io/topics/admin/
#' - Valkey, licença BSD 3-Clause: https://github.com/valkey-io/valkey/blob/unstable/COPYING
#' - Documentação do Valkey, licença CC BY-SA 4.0: https://valkey.io/topics/
#'
#' @md
#'
#' @author
#' {{< include /authors/authors.qmd >}}

# ──────────────────────────────────────────────────────────────────────────────────────────────────
# SETUP
# ──────────────────────────────────────────────────────────────────────────────────────────────────

# Pasta do Valkey do projeto, recebida como primeiro argumento
v_path_valkey="${1:?Informe a pasta do Valkey do projeto}"

# Pasta dos executaveis do Valkey
v_path_bin="/opt/hpc/valkey/latest/bin"

# Socket do servidor
v_path_socket="${v_path_valkey}/run/valkey.sock"

# PID do servidor ativo, lido antes do encerramento; vazio sem servidor
v_id_pid=$(cat "${v_path_valkey}/run/valkey.pid" 2> /dev/null)

# ──────────────────────────────────────────────────────────────────────────────────────────────────
# ENCERRAMENTO
# ──────────────────────────────────────────────────────────────────────────────────────────────────

# Encerra o servidor sem gravar os dados
"${v_path_bin}/valkey-cli" -s "${v_path_socket}" shutdown nosave 2> /dev/null || echo "Nenhum servidor ativo em ${v_path_socket}"

# Aguarda ate 10 s o fim do processo
[ -z "${v_id_pid}" ] || { timeout 10 bash -c "while kill -0 ${v_id_pid} 2> /dev/null; do sleep 1; done" && echo "OK: Valkey encerrado" || echo "ERRO: processo ${v_id_pid} ainda ativo; ver ${v_path_valkey}/logs/valkey.log"; }

## end
