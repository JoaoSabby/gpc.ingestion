/*
#' @title Criação da tabela de configuração CT_CONFIG_STORE
#'
#' @description
#' Cria no catálogo `im` do DuckDB a tabela `CT_CONFIG_STORE`, armazenamento chave-valor
#' das funções `Config*`, com uma coluna de lista por tipo primitivo do R e `RAW_VALUE`
#' para objetos com atributos ou estrutura.
#'
#' @details
#' Script de instalação, executado uma vez fora do pipeline; nenhuma função o chama. A
#' chave `CONFIG_KEY` é a chave primária e o CHECK exige ao menos uma coluna de valor
#' preenchida. As colunas `DOUBLE[]`, `INTEGER[]`, `BOOLEAN[]` e `VARCHAR[]` guardam
#' vetores; `RAW_VALUE` (`BLOB`) guarda o objeto serializado.
#'
#' @references
#' DuckDB Foundation. CREATE TABLE Statement e List Type.
#' https://duckdb.org/docs/sql/statements/create_table
#'
#' @md
#'
#' @author
#' {{< include /authors/authors.qmd >}}
*/
CREATE TABLE IF NOT EXISTS im.main.CT_CONFIG_STORE (
  CONFIG_KEY                 VARCHAR   NOT NULL,
  DOUBLE_VALUE               DOUBLE[]  DEFAULT NULL,
  INTEGER_VALUE              INTEGER[] DEFAULT NULL,
  LOGICAL_VALUE              BOOLEAN[] DEFAULT NULL,
  CHARACTER_VALUE            VARCHAR[] DEFAULT NULL,
  RAW_VALUE                  BLOB      DEFAULT NULL,
  CONSTRAINT PK_CT_CONFIG_STORE PRIMARY KEY (CONFIG_KEY),
  CONSTRAINT CK_CT_CONFIG_STORE_VALUE CHECK (
    DOUBLE_VALUE IS NOT NULL
    OR INTEGER_VALUE IS NOT NULL
    OR LOGICAL_VALUE IS NOT NULL
    OR CHARACTER_VALUE IS NOT NULL
    OR RAW_VALUE IS NOT NULL
  )
);
