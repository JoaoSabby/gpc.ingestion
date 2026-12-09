/*
#' @title Preparação do schema BDQ no Oracle de teste
#'
#' @description
#' Cria, no banco plugável `FREEPDB1` do contêiner Oracle de teste, as tablespaces usadas
#' pelo DDL do projeto e concede ao usuário `BDQ` as cotas e privilégios necessários.
#'
#' @details
#' Executado uma única vez pela imagem `gvenzl/oracle-free`, como `SYS`, na primeira
#' inicialização do volume de dados (pasta `/container-entrypoint-initdb.d`). O usuário
#' `BDQ` já existe nesse momento: é criado pela variável `APP_USER` do contêiner.
#'
#' 1. Muda a sessão para o banco plugável `FREEPDB1`.
#' 1. Cria as tablespaces `BDQ_001_DUUD` (dados) e `BDQ_001_IUUB` (índices).
#' 1. Concede ao `BDQ` cota ilimitada nas tablespaces e o privilégio de coletar
#'     estatísticas.
#'
#' Exclusivo do ambiente de teste: no servidor, as tablespaces e os privilégios já
#' existem.
#'
#' @references
#' Oracle Database SQL Language Reference: CREATE TABLESPACE.
#' \url{https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/CREATE-TABLESPACE.html}
#'
#' gvenzl/oracle-free: initialization scripts. \url{https://github.com/gvenzl/oci-oracle-free}
#'
#' @md
#'
#' @author
#' {{< include /authors/authors.qmd >}}
*/

-- Sessao no banco plugavel do conteiner
ALTER SESSION SET CONTAINER = FREEPDB1;

-- Tablespace de dados das tabelas do BDQ
CREATE TABLESPACE BDQ_001_DUUD
  DATAFILE '/opt/oracle/oradata/FREE/FREEPDB1/bdq_001_duud01.dbf'
  SIZE 256M AUTOEXTEND ON NEXT 64M MAXSIZE 8G;

-- Tablespace dos indices das tabelas do BDQ
CREATE TABLESPACE BDQ_001_IUUB
  DATAFILE '/opt/oracle/oradata/FREE/FREEPDB1/bdq_001_iuub01.dbf'
  SIZE 128M AUTOEXTEND ON NEXT 64M MAXSIZE 4G;

-- Cotas do BDQ nas tablespaces do projeto
ALTER USER BDQ DEFAULT TABLESPACE BDQ_001_DUUD;
ALTER USER BDQ QUOTA UNLIMITED ON BDQ_001_DUUD;
ALTER USER BDQ QUOTA UNLIMITED ON BDQ_001_IUUB;

-- Coleta de estatisticas e leitura do dicionario usadas pelo pipeline
GRANT ANALYZE ANY TO BDQ;
GRANT SELECT ANY DICTIONARY TO BDQ;
