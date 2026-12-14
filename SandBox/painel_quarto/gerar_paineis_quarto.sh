#!/usr/bin/env bash
# Prototipo: gera o Painel Global e um Painel Ingestion por tabela x mes em path_report
set -euo pipefail

v_path_project="/soft/bdq/link/ufrgs/gpc.ingestion"
v_path_prototype="${v_path_project}/SandBox/painel_quarto"
v_path_report="/soft/bdq/data/ufrgs/gpc.ingestion/painel"

# Tabela x mes com manifesto: codigo|nome|data
v_list_months="$(cd "${v_path_project}" && Rscript -e '
  suppressMessages(source("_Setup.R"))
  monthManifests <- DuckdbOracleQueryTemplate(
    fileTemplate = "oracle_select_DI_INGEST_MANIFEST_HISTORY.sql", logger = FALSE) |>
    distinct(TABLE_CODE, TABLE_NAME, DATA_REFERENCIA)
  cat(paste(monthManifests$TABLE_CODE, monthManifests$TABLE_NAME, monthManifests$DATA_REFERENCIA, sep = "|"), sep = "\n")
' 2> /dev/null)"

# O Quarto precisa rodar na pasta do .qmd
cd "${v_path_prototype}"

# Um Painel Ingestion por tabela x mes
while IFS="|" read -r v_name_code v_name_table v_date_month; do
  quarto render painel_tabela_mes.qmd --quiet \
    -P "table_code:${v_name_code}" -P "data_referencia:${v_date_month}" \
    -M "title:${v_name_table} · ${v_date_month:0:7}" \
    --output-dir "${v_path_report}/${v_name_table}/${v_date_month//-/}" --output index.html
  echo "Painel Ingestion: ${v_name_table} ${v_date_month}"
done <<< "${v_list_months}"

# Painel Global
quarto render painel_geral.qmd --quiet --output-dir "${v_path_report}" --output painel_ingestao.html
echo "Painel Global: ${v_path_report}/painel_ingestao.html"
