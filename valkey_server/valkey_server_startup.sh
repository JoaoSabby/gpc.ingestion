#' @title Inicialização do servidor Valkey do projeto GPC no HPC
#'
#' @description
#' Gera a configuração dedicada do Valkey, ajustada às CPUs, aos nós NUMA e à memória da
#' máquina em que roda, encerra o servidor ativo e inicia de novo o servidor do projeto
#' GPC, acessível só por Unix Domain Socket. Executado linha a linha no terminal bash,
#' sem `sudo`.
#'
#' @details
#' ### Funcionamento
#'
#' 1. Recebe a pasta do Valkey do projeto como primeiro argumento; no gpc.ingestion,
#'    `/soft/bdq/data/ufrgs/gpc.ingestion/Cache/valkey`.
#' 1. Lê a máquina em `/sys` e `/proc`, sem `sudo`:
#'
#' | Leitura | Uso |
#' | :--- | :--- |
#' | Nós NUMA (`/sys/devices/system/node`) | Com mais de um, usa o de mais memória livre |
#' | CPUs do nó (`cpulist`, `cpu*`) ou `nproc` | Fixação das threads e `io-threads` |
#' | Memória do nó ou `MemTotal` de `/proc/meminfo` | Cálculo de `maxmemory` |
#'
#' 1. Confere os parâmetros do kernel que só o administrador altera e mostra `OK` ou
#'    `AVISO`, sem aplicar nada:
#'
#' | Parâmetro | Esperado | Motivo |
#' | :--- | :--- | :--- |
#' | THP | qualquer | Registro: `disable-thp yes` (padrão) desliga no processo |
#' | `vm.overcommit_memory` | `1` | Sem ele, a alocação pode falhar com memória livre |
#' | `net.core.somaxconn` | `>= 511` | Abaixo, o kernel corta a fila `tcp-backlog` |
#'
#' 1. Cria as pastas `run` e `logs` nessa pasta, com acesso só do dono (`700`); `run`
#'    também é o diretório de trabalho (`dir`), pois o servidor não grava dados em disco.
#' 1. Grava `valkey.conf` na mesma pasta, a cada execução:
#'
#' | Diretiva | Valor | Efeito |
#' | :--- | :--- | :--- |
#' | `port` | `0` | Sem porta TCP |
#' | `unixsocket` | `run/valkey.sock` | Acesso local por socket |
#' | `unixsocketperm` | `700` | Socket só do dono |
#' | `daemonize` | `yes` | Segundo plano, com PID em `run` e log em `logs` |
#' | `save` e `appendonly` | `""` e `no` | Só memória, sem RDB nem AOF |
#' | `server-cpulist`, `bio-cpulist` | CPUs do nó | Threads e memória no mesmo nó |
#' | `io-threads` | CPUs / 4, de 1 a 8 | Threads de I/O para os workers paralelos do `R` |
#' | `maxmemory` | 25% da memória, até 64 GB | Limite de memória dos dados |
#' | `maxmemory-policy` | `volatile-lru` | No limite, remove só chaves com expiração |
#'
#'    Com um só nó NUMA, `server-cpulist` e `bio-cpulist` ficam de fora. Com a fixação, a
#'    memória que o servidor aloca fica no nó das suas threads (primeiro toque do Linux).
#'    `io-threads` conta a thread principal e não paraleliza a execução dos comandos, só a
#'    leitura e a escrita nos clientes; o ganho aparece com muitos workers simultâneos.
#'    Os 75% restantes da memória ficam para o DuckDB e o `R`, e cobrem o RSS acima de
#'    `used_memory` (fragmentação e buffers), que a memória liberada nem sempre devolve
#'    ao sistema operacional.
#'    Sem chaves com expiração a remover, `volatile-lru` age como `noeviction`: no
#'    limite, a escrita que pede memória falha com erro.
#'
#' 1. Encerra o servidor ativo no socket, se houver (`SHUTDOWN NOSAVE`).
#' 1. Inicia `valkey-server` com a configuração e espera até 10 s a resposta `PONG` pelo
#'    socket. Os dados são perdidos a cada reinício.
#'
#' Um cliente `R` se conecta pelo socket com `redux::hiredis(path = <socket>)`.
#' O encerramento avulso fica em `valkey_server_shutdown.sh`.
#'
#' @references
#' - Valkey, Configuration: https://valkey.io/topics/valkey.conf/
#' - Valkey, Key eviction: https://valkey.io/topics/lru-cache/
#' - Valkey, Memory optimization: https://valkey.io/topics/memory-optimization/
#' - Valkey, Administration: https://valkey.io/topics/admin/
#' - Valkey, Diagnosing latency issues: https://valkey.io/topics/latency/
#' - Valkey, SHUTDOWN: https://valkey.io/commands/shutdown/
#' - valkey.conf de referência (`io-threads`, `server-cpulist`, `disable-thp`):
#'   https://github.com/valkey-io/valkey/blob/unstable/valkey.conf
#' - Linux kernel, NUMA memory policy:
#'   https://docs.kernel.org/admin-guide/mm/numa_memory_policy.html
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

# ──────────────────────────────────────────────────────────────────────────────────────────────────
# MAQUINA
# ──────────────────────────────────────────────────────────────────────────────────────────────────

# Quantidade de nos NUMA da maquina
v_n_numa=$(ls -d /sys/devices/system/node/node[0-9]* 2> /dev/null | wc -l)

# No NUMA com mais memoria livre; vazio com um no so
v_id_numa=$([ "${v_n_numa}" -gt 1 ] && awk '/MemFree/ {print $4, $2}' /sys/devices/system/node/node[0-9]*/meminfo | sort -n -r | head -1 | cut -d ' ' -f 2)

# CPUs do no escolhido, no formato do cpulist; vazio com um no so
v_list_cpu=$([ -n "${v_id_numa}" ] && cat "/sys/devices/system/node/node${v_id_numa}/cpulist")

# Quantidade de CPUs do no escolhido ou, com um no so, visiveis ao processo
v_n_cpu=$([ -n "${v_id_numa}" ] && ls -d "/sys/devices/system/node/node${v_id_numa}"/cpu[0-9]* | wc -l || nproc)

# Memoria do no escolhido ou, com um no so, da maquina (kB)
v_n_memory_kb=$([ -n "${v_id_numa}" ] && awk '/MemTotal/ {print $4}' "/sys/devices/system/node/node${v_id_numa}/meminfo" || awk '/MemTotal/ {print $2}' /proc/meminfo)

# Threads de I/O: uma para cada 4 CPUs, de 1 a 8
v_n_io_threads=$(( v_n_cpu / 4 < 1 ? 1 : (v_n_cpu / 4 > 8 ? 8 : v_n_cpu / 4) ))

# Limite de memoria: 25% da memoria, ate 64 GB (MB)
v_n_maxmemory_mb=$(( v_n_memory_kb / 4096 < 65536 ? v_n_memory_kb / 4096 : 65536 ))

# Mostra a leitura da maquina e os valores derivados
echo "Nos NUMA: ${v_n_numa}; no escolhido: ${v_id_numa:-nenhum}; CPUs: ${v_n_cpu}${v_list_cpu:+ (${v_list_cpu})}; io-threads: ${v_n_io_threads}; maxmemory: ${v_n_maxmemory_mb}mb"

# ──────────────────────────────────────────────────────────────────────────────────────────────────
# KERNEL (SO ADMINISTRADOR ALTERA)
# ──────────────────────────────────────────────────────────────────────────────────────────────────

# Transparent Huge Pages: o Valkey desliga no proprio processo (disable-thp yes); somente registro
echo "THP: $(cat /sys/kernel/mm/transparent_hugepage/enabled)"

# Overcommit: sem o valor 1, o jemalloc pode falhar ao alocar mesmo com memoria livre (aviso do Valkey)
[ "$(cat /proc/sys/vm/overcommit_memory)" -eq 1 ] && echo "OK: vm.overcommit_memory 1" || echo "AVISO: vm.overcommit_memory $(cat /proc/sys/vm/overcommit_memory); pedir ao administrador: sysctl -w vm.overcommit_memory=1"

# Fila de conexoes do socket: o kernel corta o tcp-backlog (511) acima de somaxconn
[ "$(cat /proc/sys/net/core/somaxconn)" -ge 511 ] && echo "OK: net.core.somaxconn $(cat /proc/sys/net/core/somaxconn)" || echo "AVISO: net.core.somaxconn abaixo de 511; pedir ao administrador: sysctl -w net.core.somaxconn=1024"

# ──────────────────────────────────────────────────────────────────────────────────────────────────
# PREPARACAO
# ──────────────────────────────────────────────────────────────────────────────────────────────────

# Cria as pastas de execucao e logs, com acesso so do dono
mkdir -p "${v_path_valkey}/run" "${v_path_valkey}/logs" && chmod 700 "${v_path_valkey}" "${v_path_valkey}/run" "${v_path_valkey}/logs"

# Grava a configuracao dedicada, sem porta TCP e sem gravacao em disco
cat > "${v_path_valkey}/valkey.conf" << EOF
# Desativa a porta TCP
port 0

# Habilita o acesso local por Unix Domain Socket, restrito ao dono
unixsocket ${v_path_socket}
unixsocketperm 700

# Executa em segundo plano registrando PID e log
daemonize yes
pidfile ${v_path_valkey}/run/valkey.pid
logfile ${v_path_valkey}/logs/valkey.log
dir ${v_path_valkey}/run

# Opera so em memoria, sem RDB nem AOF
save ""
appendonly no

# Fixa as threads no no NUMA escolhido; vazio com um no so
${v_list_cpu:+server-cpulist ${v_list_cpu}}
${v_list_cpu:+bio-cpulist ${v_list_cpu}}

# Threads de I/O para os workers paralelos do R, conforme as CPUs
io-threads ${v_n_io_threads}

# Limite de memoria conforme a maquina e remocao so de chaves com expiracao
maxmemory ${v_n_maxmemory_mb}mb
maxmemory-policy volatile-lru
EOF

# ──────────────────────────────────────────────────────────────────────────────────────────────────
# INICIO
# ──────────────────────────────────────────────────────────────────────────────────────────────────

# Encerra o servidor ativo no socket, se houver
"${v_path_bin}/valkey-cli" -s "${v_path_socket}" shutdown nosave 2> /dev/null && echo "Servidor ativo encerrado"

# Inicia o servidor em segundo plano com a configuracao dedicada
"${v_path_bin}/valkey-server" "${v_path_valkey}/valkey.conf"

# Aguarda ate 10 s a resposta pelo socket
timeout 10 bash -c "until '${v_path_bin}/valkey-cli' -s '${v_path_socket}' ping 2> /dev/null | grep -q PONG; do sleep 1; done" && echo "Valkey ativo em ${v_path_socket}" || echo "ERRO: Valkey sem resposta; ver ${v_path_valkey}/logs/valkey.log"

## end
