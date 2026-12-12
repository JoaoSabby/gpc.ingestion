#' @title Inicialização do servidor Valkey do projeto GPC no HPC
#'
#' @description
#' Gera a configuração dedicada do Valkey, encerra o servidor ativo e inicia de novo o
#' servidor do projeto GPC, acessível só por Unix Domain Socket. Executado linha a linha
#' no terminal bash, sem `sudo`.
#'
#' @details
#' ### Funcionamento
#'
#' 1. Recebe a pasta do Valkey do projeto como primeiro argumento; no gpc.ingestion,
#'    `/soft/bdq/data/ufrgs/gpc.ingestion/Cache/valkey`.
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
#' | `io-threads` | `4` | Threads de I/O para os workers paralelos do `R` |
#' | `maxmemory` | `64gb` | Limite de memória dos dados |
#' | `maxmemory-policy` | `volatile-lru` | No limite, remove só chaves com expiração |
#'
#'    Sem chaves com expiração a remover, `volatile-lru` age como `noeviction`: no
#'    limite, a escrita que pede memória falha com erro.
#'    A memória liberada nem sempre volta ao sistema operacional, então o RSS do processo
#'    pode ficar acima de `used_memory` depois de um pico.
#'
#' 1. Encerra o servidor ativo no socket, se houver (`SHUTDOWN NOSAVE`).
#' 1. Inicia `valkey-server` com a configuração e espera até 10 s a resposta `PONG` pelo
#'    socket. Os dados são perdidos a cada reinício.
#'
#' Um cliente `R` se conecta pelo socket com `redux::hiredis(path = <socket>)`.
#'
#' @references
#' - Valkey, Configuration: https://valkey.io/topics/valkey.conf/
#' - Valkey, Key eviction: https://valkey.io/topics/lru-cache/
#' - Valkey, Memory optimization: https://valkey.io/topics/memory-optimization/
#' - Valkey, Administration: https://valkey.io/topics/admin/
#' - Valkey, SHUTDOWN: https://valkey.io/commands/shutdown/
#' - valkey.conf de referência (`io-threads`):
#'   https://github.com/valkey-io/valkey/blob/unstable/valkey.conf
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

# Threads de I/O para os workers paralelos do R
io-threads 4

# Limite de memoria e remocao so de chaves com expiracao
maxmemory 64gb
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
