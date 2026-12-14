#!/usr/bin/env bash
#' @title Conferência do Quarto e das dependências do painel no servidor
#'
#' @description
#' Confere, no servidor de processamento (sem internet e sem sudo), se o Quarto e os
#' pacotes R exigidos pelo painel da ingestão em Quarto estão disponíveis, e faz um
#' teste de renderização de um dashboard autocontido.
#'
#' @details
#' ### Uso
#'
#' ```bash
#' bash conferir_quarto.sh 2>&1 | tee conferir_quarto.log
#' ```
#'
#' Não instala nada e não acessa a internet. Grava somente numa pasta temporária criada
#' com `mktemp` em `TMPDIR`, apagada no fim.
#'
#' ### Etapas
#'
#' 1. Mostra o executável e a versão do Quarto e do Pandoc, as ferramentas embutidas
#'     (Dart Sass, Deno, esbuild) e as variáveis `QUARTO_*` do ambiente.
#' 1. Roda `quarto check install` e `quarto check knitr` (R, knitr e rmarkdown que o
#'     Quarto enxerga).
#' 1. Lista as extensões do Quarto instaladas no projeto `gpc.ingestion`.
#' 1. Mostra a versão do R e de cada pacote usado pelo painel, ou `AUSENTE`.
#' 1. Renderiza um dashboard mínimo com `reactable`, `echarts4r` e seletor em JavaScript,
#'     com `embed-resources: true`, e procura referências externas (`http`) no HTML.
#'
#' Cada etapa que falha mostra `FALHOU` e o script segue para a próxima.
#'
#' @references
#' Quarto. Dashboards. \url{https://quarto.org/docs/dashboards/}
#'
#' Quarto. HTML Basics, self-contained.
#' \url{https://quarto.org/docs/output-formats/html-basics.html#self-contained}
#'
#' @md
#'
#' @author
#' {{< include /authors/authors.qmd >}}

set -uo pipefail

# ──────────────────────────────────────────────────────────────────────────────────────────────────
# SETUP
# ──────────────────────────────────────────────────────────────────────────────────────────────────

# Projeto do gpc.ingestion no servidor
v_path_project="/soft/bdq/link/ufrgs/gpc.ingestion"

# Pasta temporaria do teste de renderizacao, apagada no fim
v_path_test="$(mktemp -d "${TMPDIR:-/tmp}/conferir_quarto.XXXXXX")"
trap 'rm -rf "${v_path_test}"' EXIT

# Pacotes R usados pelo painel
v_list_packages_r="rmarkdown knitr htmltools htmlwidgets bslib sass reactable echarts4r jsonlite yaml quarto"

# ──────────────────────────────────────────────────────────────────────────────────────────────────
# FUNCOES
# ──────────────────────────────────────────────────────────────────────────────────────────────────

# Imprime o titulo de uma etapa
print_step() {
  echo
  echo "=== $1 ==="
}

# Roda um comando e avisa quando falha, sem interromper o script
run_check() {
  "$@" 2>&1 || echo "FALHOU: $*"
}

# Mostra executavel e versao do Quarto e das ferramentas embutidas
show_quarto_version() {
  print_step "Quarto"
  run_check command -v quarto
  run_check quarto --version
  run_check quarto pandoc --version
  echo "Ferramentas embutidas:"
  run_check find "$(dirname "$(readlink -f "$(command -v quarto)")")/tools" -maxdepth 3 -type f -executable
  env | grep -E '^QUARTO_' || echo "Nenhuma variavel QUARTO_ definida."
}

# Roda as conferencias do proprio Quarto
check_quarto_install() {
  print_step "quarto check install"
  run_check quarto check install
  print_step "quarto check knitr"
  run_check quarto check knitr
}

# Lista as extensoes do Quarto do projeto
list_quarto_extensions() {
  print_step "Extensoes do Quarto em ${v_path_project}"
  (cd "${v_path_project}" && run_check quarto list extensions)
}

# Mostra a versao do R e dos pacotes do painel
show_packages_r() {
  print_step "R e pacotes"
  run_check command -v Rscript
  run_check Rscript -e "
    cat(R.version.string, '\n')
    for(packageName in strsplit('${v_list_packages_r}', ' ')[[1]]){
      packageVersion <- tryCatch(as.character(utils::packageVersion(packageName)), error = function(e) 'AUSENTE')
      cat(packageName, packageVersion, '\n')
    }
  "
}

# Renderiza um dashboard minimo autocontido e procura referencias externas
render_test_dashboard() {
  print_step "Teste de renderizacao autocontida"
  cat > "${v_path_test}/teste.qmd" <<'QMD'
---
title: "Teste"
format:
  dashboard:
    embed-resources: true
---

# Pagina

## Linha

```{r}
library(htmltools)
library(reactable)
library(echarts4r)
tagList(
  tags$select(id = "teste-select", tags$option("A"), tags$option("B")),
  tags$script("document.getElementById('teste-select').value = 'B';"),
  reactable(head(mtcars)),
  e_charts(head(mtcars), mpg) |> e_bar(hp)
)
```
QMD
  (cd "${v_path_test}" && run_check quarto render teste.qmd)
  if [ -s "${v_path_test}/teste.html" ]; then
    echo "HTML gerado: $(du -h "${v_path_test}/teste.html" | cut -f1)"
    local n_external
    n_external="$(grep -oE '(src|href)="https?://[^"]+"' "${v_path_test}/teste.html" | wc -l)"
    echo "Referencias externas (src/href http): ${n_external}"
    grep -oE '(src|href)="https?://[^"]+"' "${v_path_test}/teste.html" | head -5
  else
    echo "FALHOU: teste.html nao foi gerado"
  fi
}

# ──────────────────────────────────────────────────────────────────────────────────────────────────
# EXECUCAO
# ──────────────────────────────────────────────────────────────────────────────────────────────────

show_quarto_version
check_quarto_install
list_quarto_extensions
show_packages_r
render_test_dashboard
echo
echo "Conferencia concluida."

####
## Fim
#
