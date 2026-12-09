/*
#' @title Usuário e tablespaces do BDQ no Oracle 19c de teste
#'
#' @description
#' Cria, no banco plugável `ORCLPDB1` da imagem oficial do Oracle Database 19c Enterprise
#' Edition, as tablespaces do projeto e o usuário `BDQ`, com as cotas e os privilégios
#' usados pelo teste integrado.
#'
#' @details
#' Executado uma única vez pela imagem oficial, como `SYS`, ao fim da criação do banco
#' (pasta `/opt/oracle/scripts/setup`), quando o `docker/compose.oracle19.yaml` é usado.
#'
#' 1. Muda a sessão para o banco plugável `ORCLPDB1`.
#' 1. Cria as tablespaces `BDQ_001_DUUD` (dados) e `BDQ_001_IUUB` (índices).
#' 1. Cria o usuário `BDQ` com a senha de teste `BdqTeste_2026`, a mesma que o
#'     `compose.oracle19.yaml` informa ao contêiner `ludu`.
#' 1. Concede as cotas e os privilégios de criação, de coleta de estatísticas e de leitura
#'     do dicionário.
#'
#' Exclusivo do ambiente de teste: no servidor, o usuário, as tablespaces e os privilégios
#' já existem.
#'
#' @references
#' Oracle Database SQL Language Reference 19c: CREATE USER.
#' \url{https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/CREATE-USER.html}
#'
#' Oracle Docker Images: running scripts after setup.
#' \url{https://github.com/oracle/docker-images/tree/main/OracleDatabase/SingleInstance}
#'
#' @md
#'
#' @author
#' {{< include /authors/authors.qmd >}}
*/

-- Sessao no banco plugavel da imagem oficial
ALTER SESSION SET CONTAINER = ORCLPDB1;

-- Tablespace de dados das tabelas do BDQ
CREATE TABLESPACE BDQ_001_DUUD
  DATAFILE '/opt/oracle/oradata/ORCLCDB/ORCLPDB1/bdq_001_duud01.dbf'
  SIZE 256M AUTOEXTEND ON NEXT 64M MAXSIZE 8G;

-- Tablespace dos indices das tabelas do BDQ
CREATE TABLESPACE BDQ_001_IUUB
  DATAFILE '/opt/oracle/oradata/ORCLCDB/ORCLPDB1/bdq_001_iuub01.dbf'
  SIZE 128M AUTOEXTEND ON NEXT 64M MAXSIZE 4G;

-- Usuario do schema BDQ, com a senha de teste do compose
CREATE USER BDQ IDENTIFIED BY BdqTeste_2026
  DEFAULT TABLESPACE BDQ_001_DUUD
  QUOTA UNLIMITED ON BDQ_001_DUUD
  QUOTA UNLIMITED ON BDQ_001_IUUB;

-- Privilegios de conexao e de criacao de objetos
GRANT CREATE SESSION, CREATE TABLE, CREATE VIEW, CREATE SEQUENCE, CREATE PROCEDURE TO BDQ;

-- Coleta de estatisticas e leitura do dicionario usadas pelo pipeline
GRANT ANALYZE ANY TO BDQ;
GRANT SELECT ANY DICTIONARY TO BDQ;
