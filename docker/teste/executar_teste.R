#' @title Roteiro do teste integrado
#'
#' @description
#' Executa o teste integrado do pipeline no ambiente Docker: prepara os dados, roda os
#' cenários com o limite de rejeição desligado e confere os resultados.
#'
#' @details
#' Executado dentro do contêiner `ludu`, a partir da pasta do projeto:
#'
#' ```bash
#'
#' docker compose exec -T ludu Rscript docker/teste/executar_teste.R
#'
#' ```
#'
#' Os cenários 1 a 6, em `executar_cenarios.R`, rejeitam linhas de propósito e rodam com
#' `max_rejected_pct` 100; a configuração original volta mesmo quando um cenário falha. O
#' cenário do limite de 2\% e o de arquivo repetido no MERGE rodam com a configuração
#' original. Em cada cenário, `CheckVoilaProgress()` confere no Voilà o estado final do
#' pipeline de cada tabela processada. Ao fim, imprime `TESTE CONCLUIDO` quando todas as verificações passam.
#'
#' @references
#' Nenhuma referência verificável identificada.
#'
#' @md
#'
#' @author
#' {{< include /authors/authors.qmd >}}

# Pacotes e funcoes do projeto
source("/soft/bdq/link/ufrgs/gpc.ingestion/_Setup.R")

# Funcoes auxiliares do roteiro de teste
source("docker/teste/RunExpectedError.R")
source("docker/teste/ShowOracle.R")
source("docker/teste/WriteTestZip.R")
source("docker/teste/ComposeTestLayout.R")
source("docker/teste/dados_teste.R")
source("docker/teste/CheckVoilaProgress.R")

# Configuracao original; os cenarios 1 a 6 rejeitam linhas de proposito e rodam sem limite
configLines <- readLines("config.yaml")
writeLines(
  stri_replace_first_regex(configLines, "^max_rejected_pct:.*$", "max_rejected_pct: 100"),
  "config.yaml"
)

# Cenarios 1 a 6; a configuracao original volta mesmo quando um cenario falha
tryCatch(
  expr = source("docker/teste/executar_cenarios.R"),
  finally = writeLines(configLines, "config.yaml")
)

message("\n#### 7. IngestCurrent: mes 2026-12, limite de 2% de rejeitadas e arquivo repetido")
stopifnot(any(grepl("^max_rejected_pct: 2$", configLines)))
# A unidade que falha deixa a _STAGE, recriada quando a unidade roda de novo; o arquivo
# repetido nao deixa a pasta dos TXT extraidos
contaLines12 <- c("1;A;12;20250115", "2;X;22;")
bordaLines12 <- c(bordaLines, "12;7;;;;", "13;8;;;;")
WriteTestZip(
  zipPath  = "/soft/bdq/data/Entrada/extratoresantigos/bdqv01_20261201.zip",
  zipFiles = list(
    tstv01_20261201.txt = contaLines12,
    tstv01_20261201_layout.txt = ComposeTestLayout(layoutConta, contaLines12, "20261201"),
    tstv03_20261201.txt = bordaLines12,
    tstv03_20261201_layout.txt = ComposeTestLayout(layoutBorda, bordaLines12, "20261201")
  )
)
limitError <- RunExpectedError("IngestCurrent acima do limite", IngestCurrent())
stopifnot(
  grepl("tstv01: .*acima do limite", conditionMessage(limitError)),
  !grepl("tstv03", conditionMessage(limitError))
)
CheckVoilaProgress(c(tstv01 = "error", tstv03 = "done"))
checkDecember <- DuckdbOracleQuery(paste(
  "SELECT",
  "(SELECT COUNT(*) FROM BDQ.TST_CONTA WHERE DATA_REFERENCIA = DATE '2026-12-01') AS N_CONTA_12,",
  "(SELECT COUNT(*) FROM BDQ.DI_INGEST_MANIFEST WHERE TABLE_CODE = 'tstv01'",
  "  AND DATA_REFERENCIA = DATE '2026-12-01' AND INGEST_PHASE = 'VALIDATED') AS N_VALIDATED,",
  "(SELECT COUNT(*) FROM BDQ.DI_INGEST_AUDIT a JOIN BDQ.DI_INGEST_MANIFEST m",
  "  ON m.ID_DI_INGEST_RUN = a.ID_DI_INGEST_RUN",
  "  AND m.ID_DI_INGEST_MANIFEST = a.ID_DI_INGEST_MANIFEST",
  "  WHERE m.TABLE_CODE = 'tstv01' AND m.DATA_REFERENCIA = DATE '2026-12-01') AS N_AUDIT_12,",
  "(SELECT COUNT(*) FROM BDQ.DI_INGEST_MANIFEST WHERE TABLE_CODE = 'tstv03'",
  "  AND DATA_REFERENCIA = DATE '2026-12-01' AND INGEST_PHASE = 'CONCLUDED'",
  "  AND ID_DI_INGEST_MANIFEST_ORIGINAL IS NOT NULL) AS N_SAME_FILE,",
  "(SELECT COUNT(*) FROM USER_TABLES WHERE TABLE_NAME LIKE '%\\_STAGE' ESCAPE '\\'",
  "  AND TABLE_NAME <> 'DI_EXCEPTION_STAGE') AS N_STAGE",
  "FROM DUAL"
))
print(checkDecember, row.names = FALSE)
stopifnot(
  checkDecember$N_CONTA_12 == 0,
  checkDecember$N_VALIDATED == 1,
  checkDecember$N_AUDIT_12 == 1,
  checkDecember$N_SAME_FILE == 1,
  checkDecember$N_STAGE == 1,
  !dir.exists(file.path(ConfigGet("path_store"), "20261201", "tstv03.TST_BORDA", "extracted_txt")),
  length(list.files("/soft/bdq/data/Entrada/extratoresantigos")) == 1L
)
message("\nTESTE CONCLUIDO: todas as verificacoes passaram.")

####
## Fim
#
