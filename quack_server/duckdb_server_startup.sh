#' @title Inicialização dos servidores Quack do DuckDB no HPC (base nativa e em memória)
#'
#' @description
#' Encerra os servidores Quack ativos e inicia de novo os dois servidores usados pelos
#' projetos: a base nativa do DuckDB na porta 9494 (prefixo `qk`) e uma base em memória na
#' porta 9696 (prefixo `im`). Executado linha a linha no terminal bash, sem `sudo`.
#'
#' @details
#' ### Funcionamento
#'
#' 1. Cada servidor é um processo `duckdb` que lê `duckdb_server_startup.sql` (`-init`),
#'    com threads, memória e temporários em `DUCKDB_THREADS_LIMIT`, `DUCKDB_MEMORY_LIMIT`,
#'    `DUCKDB_SPILL_DIR` e `DUCKDB_SPILL_LIMIT`, e recebe o segredo e o `quack_serve` por
#'    `-cmd`.
#' 1. Cada servidor roda sob `numactl` no perfil NUMA de `DUCKDB_QK_NUMA` e
#'    `DUCKDB_IM_NUMA`, com os mesmos núcleos e a mesma política de memória do wrapper
#'    `R` do HPC; as threads do processo seguem o perfil. Com a variável vazia, o servidor
#'    roda sem `numactl`, com uma thread por CPU visível (ambiente de teste).
#'
#' | Perfil | `numactl` | Threads |
#' | :--- | :--- | :--- |
#' | `numa_0` | `--membind=0 --physcpubind=0,2,...,46` | 24 |
#' | `numa_1` | `--membind=1 --physcpubind=1,3,...,47` | 24 |
#' | `numa_all` | `--interleave=all --physcpubind=2-47` | 46 |
#' 1. A pasta de temporários de cada servidor fica em `DUCKDB_SPILL/qk` e
#'    `DUCKDB_SPILL/im`, no NVMe, e é esvaziada depois que o servidor anterior termina.
#' 1. O token é lido de `DUCKDB_QUACK_TOKEN`, definido em `/opt/hpc/oracle/secrets.env`, pela
#'    função `getenv` do executável `duckdb`; o valor não aparece na lista de processos nem
#'    nos logs.
#' 1. O processo `duckdb` lê comandos da entrada padrão; um `sleep infinity` renomeado
#'    (`duckdb_qk_keepalive`, `duckdb_im_keepalive`) mantém essa entrada aberta.
#'    O encerramento finaliza o `sleep` (`pkill -f duckdb_qk_keepalive`): o `duckdb` recebe
#'    fim de entrada e fecha o banco de forma limpa (checkpoint); o script aguarda esse fim,
#'    até 120 s, antes de reabrir a base.
#'    Os dados da base em memória (`im`) são perdidos a cada reinício.
#' 1. Os servidores escutam somente em `localhost` (HTTP sem TLS).
#'
#' ### Pastas e arquivos
#'
#' | Item | Caminho |
#' | :--- | :--- |
#' | Base nativa (`qk`) | `/soft/bdq/data/ufrgs/gpc.duckdb/analytics.duckdb` |
#' | Logs | `/soft/bdq/log/ufrgs/gpc.duckdb/qk.log` e `im.log` |
#' | Temporários | `DUCKDB_SPILL/qk` e `DUCKDB_SPILL/im`, no NVMe |
#' | Token | `DUCKDB_QUACK_TOKEN` em `/opt/hpc/oracle/secrets.env` |
#'
#' ### Memória (1,6 TB, 2 nós NUMA)
#'
#' `DUCKDB_QK_MEMORY_LIMIT` e `DUCKDB_IM_MEMORY_LIMIT` ficam em valor absoluto. A soma dos
#' dois servidores, das sessões cliente (`duckdb_client_startup.sql`) e do Oracle (SGA e
#' PGA), que roda na mesma máquina, com folga para o sistema, não pode passar da RAM.
#'
#' ### Transparent Huge Pages
#'
#' O script só mostra a configuração de THP do kernel (`enabled` e `defrag`), para
#' registro no terminal; alterá-la exige `sudo`.
#'
#' @references
#' - DuckDB, Quack Remote Protocol: https://duckdb.org/docs/2.0/quack/overview
#' - DuckDB, CLI Arguments: https://duckdb.org/docs/2.0/clients/cli/arguments
#' - DuckDB, Configuration: https://duckdb.org/docs/2.0/configuration/overview
#'
#' @md
#'
#' @author
#' {{< include /docs/authors.qmd >}}

# ──────────────────────────────────────────────────────────────────────────────────────────────────
# SETUP
# ──────────────────────────────────────────────────────────────────────────────────────────────────

# Carrega as variaveis de ambiente do DuckDB HPC
source "/opt/hpc/scripts/duckdb/duckdb_config.sh"

# Confere se cada caminho informado existe
for v_path_check in "${DUCKDB_BIN}" "${DUCKDB_SERVER_STARTUP:?DUCKDB_SERVER_STARTUP vazio}" "$(dirname "${DUCKDB_QK_DATABASE}")" "${DUCKDB_SECRET}" "${DUCKDB_SPILL:?DUCKDB_SPILL vazio}"; do [ -e "${v_path_check}" ] && echo "OK: ${v_path_check}" || echo "ERRO: ${v_path_check}"; done

# Opcoes do numactl de cada perfil NUMA (mesma convencao do wrapper R do HPC)
declare -A v_list_numa_options=([numa_0]="--membind=0 --physcpubind=0,2,4,6,8,10,12,14,16,18,20,22,24,26,28,30,32,34,36,38,40,42,44,46" [numa_1]="--membind=1 --physcpubind=1,3,5,7,9,11,13,15,17,19,21,23,25,27,29,31,33,35,37,39,41,43,45,47" [numa_all]="--interleave=all --physcpubind=2-47")

# Threads de cada perfil NUMA (nucleos fisicos do perfil); sem perfil, uma por CPU visivel
declare -A v_list_numa_threads=([numa_0]=24 [numa_1]=24 [numa_all]=46 [none]=$(nproc))

# Confere o perfil NUMA de cada servidor e o numactl
for v_name_numa in "${DUCKDB_QK_NUMA:-none}" "${DUCKDB_IM_NUMA:-none}"; do [ -n "${v_list_numa_threads[${v_name_numa}]}" ] && echo "OK: perfil ${v_name_numa}" || echo "ERRO: perfil NUMA invalido: ${v_name_numa}"; done; [ -z "${DUCKDB_QK_NUMA}${DUCKDB_IM_NUMA}" ] || [ -x /usr/bin/numactl ] || echo "ERRO: /usr/bin/numactl nao encontrado"

# Mostra a configuracao de Transparent Huge Pages do kernel (somente registro)
echo "THP enabled: $(cat /sys/kernel/mm/transparent_hugepage/enabled); defrag: $(cat /sys/kernel/mm/transparent_hugepage/defrag)"

# Carrega o token e o exporta para os processos duckdb
source "${DUCKDB_SECRET}" && export DUCKDB_QUACK_TOKEN && echo "Token: ${DUCKDB_QUACK_TOKEN:+definido}"

# ──────────────────────────────────────────────────────────────────────────────────────────────────
# PREPARACAO
# ──────────────────────────────────────────────────────────────────────────────────────────────────

# Cria a pasta de logs com as mesmas permissoes para o grupo
mkdir -p "${DUCKDB_LOG}" && chmod g=u "${DUCKDB_LOG}" && echo "Logs em ${DUCKDB_LOG}"

# ──────────────────────────────────────────────────────────────────────────────────────────────────
# ENCERRAMENTO DOS SERVIDORES ATIVOS
# ──────────────────────────────────────────────────────────────────────────────────────────────────

# Encerra os processos de manutencao (keepalive); o duckdb recebe fim de entrada e fecha a base de forma limpa
pkill -f duckdb_qk_keepalive; pkill -f duckdb_im_keepalive; echo "Servidores ativos encerrados"

# Aguarda ate 120 s o fim dos processos duckdb (checkpoint) antes de reabrir a base
timeout 120 bash -c "while pgrep -f \"[u]nsigned -init ${DUCKDB_SERVER_STARTUP}\" > /dev/null; do sleep 1; done" && echo "Processos duckdb finalizados" || echo "ERRO: processo duckdb ainda ativo; ver pgrep -af duckdb. PARE AQUI"

# Esvazia as pastas de temporarios dos servidores encerrados
rm -rf "${DUCKDB_SPILL:?}/qk" "${DUCKDB_SPILL:?}/im" && mkdir -p "${DUCKDB_SPILL}/qk" "${DUCKDB_SPILL}/im" && echo "Temporarios em ${DUCKDB_SPILL}"

# ──────────────────────────────────────────────────────────────────────────────────────────────────
# INICIO
# ──────────────────────────────────────────────────────────────────────────────────────────────────

# Inicia o servidor da base nativa (qk) em segundo plano
nohup bash -c "exec -a duckdb_qk_keepalive sleep infinity | \
  DUCKDB_THREADS_LIMIT='${v_list_numa_threads[${DUCKDB_QK_NUMA:-none}]}' \
  DUCKDB_MEMORY_LIMIT='${DUCKDB_QK_MEMORY_LIMIT}' \
  DUCKDB_SPILL_DIR='${DUCKDB_SPILL}/qk' \
  DUCKDB_SPILL_LIMIT='${DUCKDB_QK_SPILL_LIMIT}' \
  ${DUCKDB_QK_NUMA:+/usr/bin/numactl ${v_list_numa_options[${DUCKDB_QK_NUMA}]}} '${DUCKDB_BIN}' -unsigned -init '${DUCKDB_SERVER_STARTUP}' \
  -cmd \"CREATE SECRET quack_hpc (TYPE quack, TOKEN getenv('DUCKDB_QUACK_TOKEN'))\" \
  -cmd \"SELECT listen_url FROM quack_serve('quack:localhost:${DUCKDB_QK_PORT}', secret = 'quack_hpc')\" \
  '${DUCKDB_QK_DATABASE}'" \
  > "${DUCKDB_LOG}/qk.log" 2>&1 &

# Informa o inicio do servidor qk
echo "qk iniciado (porta ${DUCKDB_QK_PORT})"

# Inicia o servidor da base em memoria (im) em segundo plano
nohup bash -c "exec -a duckdb_im_keepalive sleep infinity | \
  DUCKDB_THREADS_LIMIT='${v_list_numa_threads[${DUCKDB_IM_NUMA:-none}]}' \
  DUCKDB_MEMORY_LIMIT='${DUCKDB_IM_MEMORY_LIMIT}' \
  DUCKDB_SPILL_DIR='${DUCKDB_SPILL}/im' \
  DUCKDB_SPILL_LIMIT='${DUCKDB_IM_SPILL_LIMIT}' \
  ${DUCKDB_IM_NUMA:+/usr/bin/numactl ${v_list_numa_options[${DUCKDB_IM_NUMA}]}} '${DUCKDB_BIN}' -unsigned -init '${DUCKDB_SERVER_STARTUP}' \
  -cmd \"CREATE SECRET quack_hpc (TYPE quack, TOKEN getenv('DUCKDB_QUACK_TOKEN'))\" \
  -cmd \"SELECT listen_url FROM quack_serve('quack:localhost:${DUCKDB_IM_PORT}', secret = 'quack_hpc')\"" \
  > "${DUCKDB_LOG}/im.log" 2>&1 &

# Informa o inicio do servidor im
echo "im iniciado (porta ${DUCKDB_IM_PORT})"

# ──────────────────────────────────────────────────────────────────────────────────────────────────
# STATUS
# ──────────────────────────────────────────────────────────────────────────────────────────────────

# Aguarda a abertura das portas
sleep 5

# Lista as portas em escuta dos servidores
ss -ltn | grep -E ":(${DUCKDB_QK_PORT}|${DUCKDB_IM_PORT})\b" || echo "ERRO: nenhum servidor em escuta; ver ${DUCKDB_LOG}/qk.log e ${DUCKDB_LOG}/im.log"

# Mostra o final dos logs dos servidores
tail --lines 5 "${DUCKDB_LOG}/qk.log" "${DUCKDB_LOG}/im.log"

## end
