#' @title Teste 03: telemetria do autometric gravada no on.exit()
#' @usage Rscript testes/03_autometric_on_exit.R
#' @description Confirma que o autometric grava a telemetria de um node dentro de on.exit(), inclusive quando o node termina com erro, e que um node curto nao gera linhas.
#' @details
#' Fluxo logico:
#' 1. Confere se o pacote autometric esta instalado; sem ele, o teste para.
#' 2. Cria uma pasta temporaria com a subpasta telemetry/, como no store do targets.
#' 3. Simula tres nodes: um normal de 3 segundos, um que termina com erro e um curto de 0,3 segundo.
#' 4. Cada node inicia o registro com log_start() e o encerra com log_stop() no on.exit().
#' 5. Confere as linhas de cada log com log_read() e o nome do node em cada linha.
#' 6. Remove a pasta temporaria.
#'
#' Funcoes chamadas:
#' - autometric::log_start(), autometric::log_stop(), autometric::log_read()
#'
#' Regra do pacote: o registro so pode ter um processo ativo por vez, por isso cada node chama log_stop() antes de log_start().
#' @returns invisible(TRUE) quando o teste passa; erro quando falha.
#' @seealso 01_oracle_blob.R, 02_zipfs_store_rejects.R
#' @references plano_producao.md, secao 9 (telemetria) e secao 13, item 8

# Sem o pacote autometric, a telemetria nao existe: o teste para
if (!requireNamespace("autometric", quietly = TRUE)) {
  stop("TESTE 03 FALHOU: pacote autometric nao instalado", call. = FALSE)
}

# Pasta temporaria que simula o store do targets, com a subpasta telemetry
v_dir_store <- tempfile("store_teste_")
v_dir_tel <- file.path(v_dir_store, "telemetry")
dir.create(v_dir_tel, recursive = TRUE)

# Node normal: roda 3 segundos e termina sem erro
v_log_ok <- file.path(v_dir_tel, "node_ok.log")
(function() {
  # Encerra qualquer registro anterior antes de iniciar um novo
  try(autometric::log_stop(), silent = TRUE)
  # Inicia a gravacao a cada 1 segundo, para o processo atual, com o nome do node
  autometric::log_start(v_log_ok, seconds = 1, pids = c(node_ok = Sys.getpid()))
  # Garante que o registro seja encerrado mesmo se o node falhar
  on.exit(autometric::log_stop())
  # Simula o trabalho do node
  Sys.sleep(3)
})()

# Node que termina com erro: o registro tem que ser gravado e encerrado mesmo assim
v_log_erro <- file.path(v_dir_tel, "node_erro.log")
v_msg_erro <- tryCatch(
  (function() {
    # Encerra qualquer registro anterior antes de iniciar um novo
    try(autometric::log_stop(), silent = TRUE)
    # Inicia a gravacao para o processo atual, com o nome do node
    autometric::log_start(v_log_erro, seconds = 1, pids = c(node_erro = Sys.getpid()))
    # Garante que o registro seja encerrado mesmo se o node falhar
    on.exit(autometric::log_stop())
    # Simula o trabalho e o erro do node
    Sys.sleep(3)
    stop("erro simulado")
  })(),
  error = function(e) conditionMessage(e)
)

# Node curto: termina em 0,3 segundo, antes do primeiro intervalo de 1 segundo
v_log_curto <- file.path(v_dir_tel, "node_curto.log")
(function() {
  # Encerra qualquer registro anterior antes de iniciar um novo
  try(autometric::log_stop(), silent = TRUE)
  # Inicia a gravacao para o processo atual, com o nome do node
  autometric::log_start(v_log_curto, seconds = 1, pids = c(node_curto = Sys.getpid()))
  # Garante que o registro seja encerrado mesmo se o node falhar
  on.exit(autometric::log_stop())
  # Simula o trabalho curto do node
  Sys.sleep(0.3)
})()

# Le os logs gravados; o log de um node que nao gerou linhas pode nao existir ou estar vazio
v_df_ok <- autometric::log_read(v_log_ok)
v_df_erro <- autometric::log_read(v_log_erro)
v_tem_curto <- file.exists(v_log_curto) && file.size(v_log_curto) > 0 &&
  nrow(autometric::log_read(v_log_curto)) > 0

# Criterios: linhas no node normal, com o nome do node em cada linha
v_ok_normal <- nrow(v_df_ok) > 0 && "name" %in% names(v_df_ok) && all(v_df_ok$name == "node_ok")

# Criterios: linhas no node com erro, e a mensagem de erro preservada
v_ok_erro <- nrow(v_df_erro) > 0 && identical(v_msg_erro, "erro simulado")

# Criterio: node curto sem linhas nao e falha
v_ok_curto <- !v_tem_curto

# Remove a pasta temporaria com os logs
unlink(v_dir_store, recursive = TRUE)

# Encerra com erro indicando o criterio que falhou
if (!v_ok_normal) stop("TESTE 03 FALHOU: node normal sem linhas ou com nome errado", call. = FALSE)
if (!v_ok_erro) stop("TESTE 03 FALHOU: node com erro sem linhas gravadas ou erro nao preservado", call. = FALSE)
if (!v_ok_curto) stop("TESTE 03 FALHOU: node curto gerou linhas", call. = FALSE)

# Confirma o sucesso
message("TESTE 03 OK: telemetria gravada no on.exit(), inclusive com erro; node curto sem linhas")
invisible(TRUE)
