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
#' | `numa_0` | `--membind=0 --physcpubind=2,4,...,46` | 23 |
#' | `numa_1` | `--membind=1 --physcpubind=3,5,...,47` | 23 |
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
#' ### Memória (1,4 TB, 2 nós NUMA)
#'
#' `DUCKDB_QK_MEMORY_LIMIT` e `DUCKDB_IM_MEMORY_LIMIT` ficam em valor absoluto. A soma dos
#' dois servidores e das sessões cliente (`duckdb_client_startup.sql`), com folga para o
#' sistema, não pode passar da RAM; o Oracle roda em outro servidor.
#'
#' ### Transparent Huge Pages
#'
#' O script só mostra a configuração de THP do kernel (`enabled` e `defrag`), para
#' registro no terminal; alterá-la exige `sudo`.
#'
#' ### jemalloc
#'
#' O executável `duckdb` do HPC foi compilado sem o jemalloc embutido. O jemalloc do HPC
#' (`DUCKDB_JEMALLOC_LIB`, em `/opt/hpc/jemalloc/latest/lib/libjemalloc.so`) é carregado em
#' cada servidor por `LD_PRELOAD`, aplicado só ao processo `duckdb` (antes do `numactl`), e
#' lê a configuração de `MALLOC_CONF`.
#'
#' | Opção | Valor | Motivo |
#' | :--- | :--- | :--- |
#' | `abort_conf` | `true` | opção inválida encerra o servidor na partida, em vez de ser ignorada |
#' | `background_thread` | `true` | threads do alocador devolvem a memória livre fora das consultas |
#' | `metadata_thp` | `auto` | huge pages para os metadados do alocador, conforme o THP do kernel |
#' | `percpu_arena` | `phycpu` | uma arena por núcleo físico, alinhada ao perfil NUMA |
#' | `dirty_decay_ms` | `30000` | páginas livres ficam 30 s antes de voltar ao sistema |
#' | `muzzy_decay_ms` | `30000` | idem para as páginas já liberadas sem devolução |
#' | `tcache` | `true` | cache por thread das alocações pequenas |
#' | `lg_tcache_max` | `15` | cache por thread para objetos de até 32 KiB |
#'
#' @references
#' - DuckDB, Quack Remote Protocol: https://duckdb.org/docs/2.0/quack/overview
#' - DuckDB, CLI Arguments: https://duckdb.org/docs/2.0/clients/cli/arguments
#' - DuckDB, Configuration: https://duckdb.org/docs/2.0/configuration/overview
#'
#' @md
#'
#' @author
#' {{< include /authors/authors.qmd >}}

# ──────────────────────────────────────────────────────────────────────────────────────────────────
# SETUP
# ──────────────────────────────────────────────────────────────────────────────────────────────────

# Carrega as variaveis de ambiente do DuckDB HPC
source "/opt/hpc/scripts/duckdb/duckdb_config.sh"

# Confere se cada caminho informado existe
for v_path_check in "${DUCKDB_BIN}" "${DUCKDB_SERVER_STARTUP:?DUCKDB_SERVER_STARTUP vazio}" "$(dirname "${DUCKDB_QK_DATABASE}")" "${DUCKDB_SECRET}" "${DUCKDB_SPILL:?DUCKDB_SPILL vazio}"; do [ -e "${v_path_check}" ] && echo "OK: ${v_path_check}" || echo "ERRO: ${v_path_check}"; done

# Opcoes do numactl de cada perfil NUMA (mesma convencao do wrapper R do HPC)
declare -A v_list_numa_options=(\
  [numa_0]="--membind=0 --physcpubind=$(seq -s, 2 2 46)" \
  [numa_1]="--membind=1 --physcpubind=$(seq -s, 3 2 47)" \
  [numa_all]="--interleave=all --physcpubind=2-47"\
)

# Threads de cada perfil NUMA (nucleos fisicos do perfil); sem perfil, uma por CPU visivel
declare -A v_list_numa_threads=(\
  [numa_0]=23 \
  [numa_1]=23 \
  [numa_all]=46 \
  [none]=$(nproc)
)

# Confere o perfil NUMA de cada servidor e o numactl
for v_name_numa in "${DUCKDB_QK_NUMA:-none}" "${DUCKDB_IM_NUMA:-none}"; do [ -n "${v_list_numa_threads[${v_name_numa}]}" ] && echo "OK: perfil ${v_name_numa}" || echo "ERRO: perfil NUMA invalido: ${v_name_numa}"; done; [ -z "${DUCKDB_QK_NUMA}${DUCKDB_IM_NUMA}" ] || [ -x /usr/bin/numactl ] || echo "ERRO: /usr/bin/numactl nao encontrado"

# Mostra a configuracao de Transparent Huge Pages do kernel (somente registro)
echo "THP enabled: $(cat /sys/kernel/mm/transparent_hugepage/enabled); defrag: $(cat /sys/kernel/mm/transparent_hugepage/defrag)"

# Biblioteca do jemalloc do HPC, carregada no duckdb por LD_PRELOAD
export DUCKDB_JEMALLOC_LIB="/opt/hpc/jemalloc/latest/lib/libjemalloc.so" && [ -f "${DUCKDB_JEMALLOC_LIB}" ] && echo "OK: ${DUCKDB_JEMALLOC_LIB}" || echo "ERRO: ${DUCKDB_JEMALLOC_LIB} nao encontrado. PARE AQUI"

# Configuracao do jemalloc lida pela biblioteca carregada por LD_PRELOAD
export MALLOC_CONF="abort_conf:true,background_thread:true,metadata_thp:auto,percpu_arena:phycpu,dirty_decay_ms:30000,muzzy_decay_ms:30000,tcache:true,lg_tcache_max:15" && echo "jemalloc: ${MALLOC_CONF}"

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
  LD_PRELOAD='${DUCKDB_JEMALLOC_LIB}' \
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
  LD_PRELOAD='${DUCKDB_JEMALLOC_LIB}' \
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
