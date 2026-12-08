# Checklist de implementação

Organizado em fases, etapas e passos, como no plano de produção (seção 6). No menor nível estão o script R e os scripts SQL de cada passo. Um item marcado foi implementado, revisado e exercitado de ponta a ponta em ambiente simulado (DuckDB local no lugar do Oracle); a validação contra o Oracle 19 é feita no ambiente de testes.

## Instalação

- [x] Tabelas de controle `DI_*`
  - SQL: `instalacao/oracle_create_DI_LOAD_TABLES.sql`

## Funções gerais novas (`gpc.gerais/Funcoes`)

- [x] `DuckdbOracleExecute.R`: comando ou bloco PL/SQL no Oracle
- [x] `DuckdbOracleQuery.R`: consulta nativa no Oracle
- [x] `FileSha256.R`: SHA-256 de arquivo
- [x] `LogNodeRun.R`: telemetria de cada passo

## Entrada e pipeline

- [x] Execução da importação: `_Main.R`
  - R: `Funcoes/IngestionGetPaths.R`, `Funcoes/IngestionNameZipFile.R`
  - SQL: `duckdb_select_DI_LOAD_RUN_STATUS.sql.template`
- [x] Data de referência (seção 5)
  - R: `Funcoes/IngestionFindReferenceDate.R`
  - SQL: `duckdb_select_DI_LOAD_RUN_LAST.sql.template`
- [x] Pipeline: `_targets.R`
  - SQL: `duckdb_select_DI_LOAD_MAPPING.sql.template`
- [x] Registro de cada passo (seção 7)
  - R: `Funcoes/IngestionRunStep.R`
  - SQL: `duckdb_select_UUIDV7.sql.template`, `oracle_merge_DI_LOAD_MANIFEST.sql.template`, `oracle_update_DI_LOAD_MANIFEST.sql.template`

## Fase Orchestration

- [x] Etapa Running
  - [x] Passo `START_RUN`
    - R: `Funcoes/IngestionStartRun.R`
    - SQL: `duckdb_select_DI_LOAD_RUN_LAST.sql.template`, `duckdb_select_UUIDV7.sql.template`, `oracle_insert_DI_LOAD_RUN.sql.template`

## Fase Ingestion

- [x] Etapa Extracting
  - [x] Passo `EXTRACT_TXT`
    - R: `Funcoes/IngestionExtractTxt.R`, `Funcoes/IngestionExtractZipEntry.R`
    - SQL: `duckdb_select_DI_LOAD_MANIFEST_HASH.sql.template`
  - [x] Passo `EXTRACT_LAYOUT`
    - R: `Funcoes/IngestionExtractLayout.R`, `Funcoes/IngestionExtractZipEntry.R`
- [x] Etapa Staging
  - [x] Passo `READ_LAYOUT`
    - R: `Funcoes/IngestionReadLayout.R`
    - SQL: `duckdb_select_LAYOUT_FILE.sql.template`
  - [x] Passo `STAGE_TXT`
    - R: `Funcoes/IngestionStageTxt.R`
    - SQL: `duckdb_create_TABLE_STAGE.sql.template`, `duckdb_select_TABLE_STAGE_COUNT.sql.template`

## Fase Transformation

- [x] Etapa Cleansing
  - [x] Passo `CLEANSE_STAGE`
    - R: `Funcoes/IngestionCleanseStage.R`
    - SQL: `duckdb_create_TABLE_CLEAN.sql.template`
  - [x] Passo `READ_CONSTRAINTS`
    - R: `Funcoes/IngestionReadConstraints.R`
    - SQL: `oracle_select_TABLE_COLUMNS.sql.template`, `oracle_select_TABLE_CHECKS.sql.template`, `oracle_select_TABLE_PRIMARY_KEY.sql.template`
- [x] Etapa Conforming
  - [x] Passo `VALIDATE_STAGE`
    - R: `Funcoes/IngestionValidateStage.R`
    - SQL: `duckdb_create_TABLE_TYPED.sql.template`, `duckdb_select_TABLE_AUDIT_RULE.sql.template`, `duckdb_select_TABLE_AUDIT_PRIMARY_KEY.sql.template`, `duckdb_create_TABLE_AUDIT.sql.template`, `duckdb_select_DI_LOAD_MANIFEST_ID.sql.template`, `oracle_delete_DI_LOAD_AUDIT.sql.template`, `duckdb_insert_DI_LOAD_AUDIT.sql.template`, `duckdb_select_TABLE_AUDIT_COUNT.sql.template`
  - [x] Passo `CONFORM_TABLE`
    - R: `Funcoes/IngestionConformTable.R`
    - SQL: `duckdb_create_TABLE_CONFORMED.sql.template`, `duckdb_select_TABLE_CONFORMED_COUNT.sql.template`, `duckdb_select_TABLE_STAGE_COUNT.sql.template`

## Fase Serving

- [x] Etapa Loading
  - [x] Passo `COPY_LOAD`
    - R: `Funcoes/IngestionCopyLoad.R`
    - SQL: `oracle_create_TABLE_LOAD.sql.template`, `duckdb_copy_TABLE_LOAD.sql.template`, `oracle_select_TABLE_LOAD_COUNT.sql.template`
  - [x] Passo `INSERT_TABLE`
    - R: `Funcoes/IngestionInsertTable.R`
    - SQL: `oracle_select_TABLE_REFERENCE_COUNT.sql.template`, `oracle_insert_TABLE_DATA_REFERENCIA.sql.template`, `oracle_alter_TABLE_READ_WRITE.sql.template`, `oracle_insert_TABLE_PRIMARY_KEY.sql.template`
- [x] Etapa Reconciling
  - [x] Passo `RECONCILE_TABLE`
    - R: `Funcoes/IngestionReconcileTable.R`
    - SQL: `oracle_select_TABLE_LOAD_MISSING.sql.template`
  - [x] Passo `SEAL_TABLE`
    - R: `Funcoes/IngestionSealTable.R`
    - SQL: `oracle_alter_PARTITION_READ_ONLY.sql.template`, `oracle_alter_TABLE_READ_ONLY.sql.template`, `oracle_gather_TABLE_STATS.sql.template`, `oracle_drop_TABLE_LOAD.sql.template`

## Fase Orchestration (fechamento)

- [x] Etapa Running
  - [x] Passo `FINISH_RUN`
    - R: `Funcoes/IngestionFinishRun.R`
    - SQL: `duckdb_drop_TABLE_WORK.sql.template`, `oracle_update_DI_LOAD_RUN.sql.template`

## Cenários exercitados em ambiente simulado

- [x] Carga de setembro: TXT em UTF-8 e em CP1252, erros de CHECK, tipo, tamanho, quantidade de campos e PK duplicada, coluna a mais no layout.
- [x] Falha em `COPY_LOAD` de uma tabela: a outra tabela conclui, a execução fica em aberto e o erro fica no manifesto.
- [x] Reexecução: a tabela com falha recomeça em `COPY_LOAD`; 23 passos pulados; execução concluída.
- [x] Mês seguinte sem ZIPs: parada com aviso, sem abrir registro.
- [x] TXT de tabela no modo DATA_REFERENCIA repetido de outro mês: `FAIL` em `EXTRACT_TXT`; a tabela no modo PRIMARY_KEY conclui.

## Pendente no ambiente de testes (Oracle 19)

- [ ] Blocos PL/SQL, `MERGE` do manifesto e dicionário (`ALL_TAB_COLS`, `ALL_CONSTRAINTS`).
- [ ] `COPY` do oraduck para a `_LOAD`.
- [ ] Partição `READ ONLY` e renomeação da partição do mês.
- [ ] CHECKs do Oracle avaliados no DuckDB (sintaxe exclusiva do Oracle falha no passo).
