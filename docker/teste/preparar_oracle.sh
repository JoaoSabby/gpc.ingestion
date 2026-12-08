#!/usr/bin/env bash
#' @title Preparação das tabelas do teste integrado no Oracle
#'
#' @description
#' Cria no schema `BDQ` do Oracle de teste as tabelas de controle `DI_LOAD_*` e as
#' tabelas de dados do teste, recomeçando do zero a cada execução.
#'
#' @details
#' Executado dentro do contêiner `oracle` do `docker/compose.yaml`:
#'
#' ```bash
#' docker compose exec oracle bash /opt/gi/teste/preparar_oracle.sh
#' ```
#'
#' 1. Remove os objetos do `BDQ` deixados por uma execução anterior.
#' 1. Executa o `instalacao/oracle_create_DI_LOAD_TABLES.sql`. A cláusula
#'     `NO ROW ARCHIVAL` é retirada só nesta cópia: o Oracle 23 recusa a cláusula no
#'     `CREATE TABLE` (ORA-38397).
#' 1. Executa o `docker/teste/oracle_create_TST_TABLES.sql`.
#'
#' Qualquer erro de SQL interrompe o script com código de saída diferente de zero.
#'
#' @references
#' SQL*Plus User's Guide and Reference: WHENEVER SQLERROR.
#' \url{https://docs.oracle.com/en/database/oracle/oracle-database/19/sqpug/}
#'
#' @md
#'
#' @author
#' {{< include /docs/authors.qmd >}}

set -euo pipefail

# Conexao do usuario BDQ no banco plugavel
v_text_connect="BDQ/${APP_USER_PASSWORD}@localhost:1521/FREEPDB1"

# Copia temporaria do DDL das tabelas de controle, removida ao sair
v_path_ddl_control=$(mktemp --suffix=.sql)
trap 'rm -f "$v_path_ddl_control"' EXIT
sed 's/^\( *\)NO ROW ARCHIVAL$/\1-- NO ROW ARCHIVAL (recusada no Oracle 23)/' \
  /opt/gi/instalacao/oracle_create_DI_LOAD_TABLES.sql > "$v_path_ddl_control"

# Remove os objetos anteriores e cria as tabelas de controle e de teste
sqlplus -s "$v_text_connect" <<SQL
WHENEVER SQLERROR EXIT FAILURE
SET FEEDBACK OFF
BEGIN
  -- Remove as tabelas do BDQ deixadas por uma execucao anterior
  FOR v_data_table IN (SELECT TABLE_NAME FROM USER_TABLES) LOOP
    EXECUTE IMMEDIATE 'ALTER TABLE ' || v_data_table.TABLE_NAME || ' READ WRITE';
    EXECUTE IMMEDIATE 'DROP TABLE ' || v_data_table.TABLE_NAME || ' CASCADE CONSTRAINTS PURGE';
  END LOOP;
END;
/
@$v_path_ddl_control
@/opt/gi/teste/oracle_create_TST_TABLES.sql
SELECT TABLE_NAME FROM USER_TABLES ORDER BY TABLE_NAME;
EXIT
SQL
echo "Tabelas do teste criadas no schema BDQ."
