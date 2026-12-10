#' @title Inicialização do contêiner de processamento de teste
#'
#' @description
#' Inicia os servidores Quack de teste (`qk` e `im`) com os scripts de `quack_server/`,
#' os mesmos do servidor de processamento, confere que respondem e mantém o contêiner
#' ativo.
#'
#' @details
#' Ponto de entrada da imagem de `docker/Dockerfile`. Os scripts de `quack_server/` são
#' montados pelo compose em `/opt/hpc/scripts/duckdb`, o caminho do servidor.
#'
#' 1. Grava o token de `QUACK_SERVER_TOKEN` em `/opt/hpc/oracle/secrets.env`, arquivo
#'    lido pelos scripts como `DUCKDB_QUACK_TOKEN`.
#' 1. Cria a pasta da base nativa (`qk`), que no servidor já existe.
#' 1. Executa `duckdb_server_startup.sh` e `duckdb_server_check.sh`; se algum servidor
#'    não responder, mostra os logs e encerra com erro.
#' 1. Mantém o processo ativo; ao parar o contêiner, executa `duckdb_server_shutdown.sh`,
#'    que fecha a base nativa de forma limpa.
#'
#' @references
#' - DuckDB, Quack Remote Protocol: https://duckdb.org/docs/2.0/quack/overview
#'
#' @md
#'
#' @author
#' {{< include /authors/authors.qmd >}}

# Pasta dos scripts dos servidores Quack
v_path_scripts="/opt/hpc/scripts/duckdb"

# Carrega as variaveis de ambiente do DuckDB HPC
source "${v_path_scripts}/duckdb_config.sh"

# Grava o token no arquivo de segredos lido pelos scripts
mkdir -p "$(dirname "${DUCKDB_SECRET}")" && printf "DUCKDB_QUACK_TOKEN='%s'\n" "${QUACK_SERVER_TOKEN:?QUACK_SERVER_TOKEN vazio}" > "${DUCKDB_SECRET}" && chmod 600 "${DUCKDB_SECRET}"

# Cria a pasta da base nativa (qk)
mkdir -p "$(dirname "${DUCKDB_QK_DATABASE}")"

# Inicia os servidores qk e im
bash "${v_path_scripts}/duckdb_server_startup.sh"

# Confere que os dois servidores respondem; sem resposta, mostra os logs e encerra com erro
v_text_check=$(bash "${v_path_scripts}/duckdb_server_check.sh")
echo "${v_text_check}"
if [ "$(grep -c " ATIVO" <<< "${v_text_check}")" -ne 2 ]; then
  cat "${DUCKDB_LOG}/qk.log" "${DUCKDB_LOG}/im.log"
  exit 1
fi

# Ao parar o conteiner, encerra os servidores de forma limpa
trap 'bash "${v_path_scripts}/duckdb_server_shutdown.sh"; exit 0' TERM INT

# Mantem o conteiner ativo enquanto os servidores atendem
sleep infinity & wait
