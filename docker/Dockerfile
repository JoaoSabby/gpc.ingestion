#' @title Imagem de teste do servidor de processamento (R, DuckDB e Instant Client)
#'
#' @description
#' Constrói uma imagem semelhante ao servidor de processamento do gpc.ingestion: R 4.6.1,
#' pacote R `duckdb` 2.0.1 com as extensões `quack`, `oracle`, `oraduck` e `encodings`
#' (e `zipfs`, `json` e `excel`, usadas pelos scripts de `SandBox/`), Oracle Instant
#' Client 19.32 e os pacotes R usados pelo pipeline.
#'
#' @details
#' Usada pelo `docker/compose.yaml`, no serviço `ludu`. A construção precisa de
#' internet; a execução, não. Os caminhos repetem os do servidor:
#'
#' | Caminho | Conteúdo |
#' | --- | --- |
#' | `/opt/oracle/instantclient_19_32` | Instant Client 19.32 (Basic) |
#' | `/opt/hpc/devtools/duckdb/extensions` | extensões do DuckDB |
#' | `/soft/bdq/link/ufrgs` | projeto e funções corporativas (montados pelo compose) |
#' | `/soft/bdq/data`, `/soft/bdq/backup` | entrada, store e backup (volumes) |
#'
#' Atrás de proxy com certificado próprio, o certificado pode ser entregue como segredo
#' de construção `ca_extra` (`docker build --secret id=ca_extra,src=<arquivo>`), com a
#' cadeia completa de certificados; ele vale só durante a construção e não fica na imagem.
#'
#' @references
#' Rocker Project. rocker/r-ver. \url{https://rocker-project.org/images/versioned/r-ver.html}
#'
#' Oracle Instant Client. \url{https://www.oracle.com/database/technologies/instant-client.html}
#'
#' DuckDB R client. \url{https://duckdb.org/docs/stable/clients/r}
#'
#' @md
#'
#' @author
#' {{< include /authors/authors.qmd >}}

FROM rocker/r-ver:4.6.1

# Versoes fixadas do ambiente
ARG INSTANT_CLIENT_DIR=1932000
ARG INSTANT_CLIENT_VERSION=19.32.0.0.0dbru
ARG DUCKDB_R_VERSION=2.0.1

# Variaveis de ambiente equivalentes as do servidor
ENV ORACLE_HOME_CLIENT=/opt/oracle/instantclient_19_32 \
    LD_LIBRARY_PATH=/opt/oracle/instantclient_19_32 \
    DUCKDB_HOME_DIRECTORY=/opt/hpc/devtools/duckdb \
    DUCKDB_EXTENSION_DIRECTORY=/opt/hpc/devtools/duckdb/extensions \
    R_DIR_GERAIS=/soft/bdq/link/ufrgs/gpc.gerais/Funcoes \
    R_DIR_TEMPLATE=/soft/bdq/link/ufrgs/gpc.ingestion/gpc.templates \
    TZ=America/Sao_Paulo \
    LANG=C.UTF-8

# Bibliotecas do sistema exigidas pelo Instant Client e pelos pacotes R
RUN --mount=type=secret,id=ca_extra,required=false \
    if [ -s /run/secrets/ca_extra ]; then export CURL_CA_BUNDLE=/run/secrets/ca_extra SSL_CERT_FILE=/run/secrets/ca_extra; fi \
    && apt-get update \
    && apt-get install -y --no-install-recommends libaio1t64 libglpk40 libuv1t64 unzip curl ca-certificates tzdata \
    && rm -rf /var/lib/apt/lists/*

# Oracle Instant Client Basic 19.32, com o vinculo do libaio exigido no Ubuntu 24.04
RUN --mount=type=secret,id=ca_extra,required=false \
    if [ -s /run/secrets/ca_extra ]; then export CURL_CA_BUNDLE=/run/secrets/ca_extra SSL_CERT_FILE=/run/secrets/ca_extra; fi \
    && mkdir -p /opt/oracle \
    && curl -fsSL -o /tmp/instantclient.zip \
       "https://download.oracle.com/otn_software/linux/instantclient/${INSTANT_CLIENT_DIR}/instantclient-basic-linux.x64-${INSTANT_CLIENT_VERSION}.zip" \
    && unzip -q /tmp/instantclient.zip -d /opt/oracle \
    && rm -rf /tmp/instantclient.zip /opt/oracle/META-INF \
    && ln -s /usr/lib/x86_64-linux-gnu/libaio.so.1t64 /opt/oracle/instantclient_19_32/libaio.so.1

# Pacotes R do pipeline, com o duckdb na versao do servidor
RUN --mount=type=secret,id=ca_extra,required=false \
    if [ -s /run/secrets/ca_extra ]; then export CURL_CA_BUNDLE=/run/secrets/ca_extra SSL_CERT_FILE=/run/secrets/ca_extra; fi \
    && Rscript -e 'install.packages(c("remotes", "DBI", "cli", "rlang", "glue", "targets", "tarchetypes", "autometric", "yaml", "zip", "digest", "mirai", "conflicted", "jsonlite", "htmltools", "bslib", "reactable", "echarts4r", "callr", "httpuv"))' \
    && Rscript -e 'remotes::install_version("duckdb", version = Sys.getenv("DUCKDB_R_VERSION"), repos = "https://p3m.dev/cran/__linux__/noble/latest", upgrade = "never")' \
    && Rscript -e 'stopifnot(as.character(packageVersion("duckdb")) == Sys.getenv("DUCKDB_R_VERSION"))' \
    && Rscript -e 'invisible(lapply(c("targets", "tarchetypes", "igraph", "fs", "autometric", "duckdb", "bslib", "reactable", "echarts4r", "callr", "httpuv"), loadNamespace))' \
    && rm -rf /tmp/downloaded_packages /tmp/Rtmp*

# Extensoes do DuckDB instaladas na pasta usada pelo servidor
RUN --mount=type=secret,id=ca_extra,required=false \
    if [ -s /run/secrets/ca_extra ]; then export CURL_CA_BUNDLE=/run/secrets/ca_extra SSL_CERT_FILE=/run/secrets/ca_extra; fi \
    && mkdir -p "${DUCKDB_EXTENSION_DIRECTORY}" \
    && Rscript -e 'con <- DBI::dbConnect(duckdb::duckdb(config = list(extension_directory = Sys.getenv("DUCKDB_EXTENSION_DIRECTORY")))); invisible(lapply(c("INSTALL quack", "INSTALL encodings", "INSTALL json", "INSTALL excel", "INSTALL oracle FROM community", "INSTALL oraduck FROM community", "INSTALL zipfs FROM community", "INSTALL yaml FROM community"), function(sqlInstall) DBI::dbExecute(con, sqlInstall))); DBI::dbDisconnect(con, shutdown = TRUE)' \
    && rm -rf /tmp/Rtmp*

# Pastas do servidor usadas pelo pipeline
RUN mkdir -p /soft/bdq/link/ufrgs /soft/bdq/data/Entrada/extratoresantigos \
      /soft/bdq/data/ufrgs/gpc.ingestion /soft/bdq/backup/csv /soft/bdq/quack

# Inicializacao dos servidores quack, que mantem o conteiner ativo
COPY quack/quack_serve.R quack/iniciar_ludu.R /opt/gi/

WORKDIR /soft/bdq/link/ufrgs/gpc.ingestion
ENTRYPOINT ["Rscript", "/opt/gi/iniciar_ludu.R"]
