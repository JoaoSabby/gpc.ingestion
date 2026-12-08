# gpc.ingestion: Plano de produção

Versão 6.1 · 08/12/2026

## 1. Objetivo e escopo

O `gpc.ingestion` faz a importação mensal de todas as tabelas contidas nos dois ZIPs do mês (`bdqv01` e `bdqv02`) para o Oracle (schema `BDQ`), passando por stage, padronização e validação no DuckDB.

**Fora do escopo:** reprocessamento, carga ou recarga de uma tabela isolada, criação de tabelas no Oracle, coluna nova no TXT, colunas derivadas, versionamento de tabela e exportação de linhagem. Esses casos terão rotinas próprias.

**Premissas**

- Toda tabela carregada já existe no Oracle, com partição, compressão, constraints e PK definidas.
- Os meses são consecutivos: cada execução carrega o mês seguinte ao último concluído.
- Os registros das tabelas de origem nunca são alterados nem apagados, só acrescentados. A carga só insere: não há `UPDATE` nem `DELETE` sobre tabelas de dados, e uma linha já carregada não é comparada com a nova (a chave basta).

**Princípios**

- **Regra fundamental:** processo enxuto e intuitivo, organizado em fases, etapas e passos encadeados de forma harmônica, com um fluxo que se explica sozinho. Robusto, seguro e eficiente: importação rápida, preparada para interrupções e reiniciável sem prejuízo.
- Uma regra para cada coisa.
- Erro em uma tabela não para as outras: é capturado e registrado no passo em que ocorreu.
- Na reexecução, cada tabela continua do passo em que parou. Passos concluídos não são refeitos.
- Todo passo que grava fora do store pode ser repetido sem duplicar dados.
- SQL curto, um template por ação. O R só orquestra.
- Todo SQL roda pela `DuckdbConnection()`. O Oracle é acessado pelos catálogos `ora` e `ora_bulk`. O projeto não usa `ConexaoDB()`.
- Funções reutilizáveis ficam em `gpc.gerais/Funcoes`. Funções exclusivas do ingestion começam com `Ingestion`.
- Nenhum nome do banco em objetos, código ou dados de teste.

## 2. Ambiente de destino

O servidor de produção recebe o projeto só por `git clone`. A execução não instala nem baixa nada: o servidor não tem acesso à internet, exceto ao GitHub.

| Item | Estado no servidor |
| --- | --- |
| R | 4.6.1 com todos os pacotes usados (`targets`, `autometric`, `duckdb`, `DBI`, `digest`, `zip`, `glue`, `fs`), compilados com Intel oneAPI 2026.2.1 (`-march=cascadelake -mtune=cascadelake -O3`) |
| DuckDB | 2.0.1 com as extensões `oracle`, `oraduck` e `encodings`, compiladas da mesma forma |
| Servidor quack | em funcionamento, com os catálogos abaixo |
| `gpc.gerais` | `DuckdbConnection()`, `DuckdbExecute()`, `DuckdbGetQuery()`, `TemplateRead()`, `TemplateRender()` e `duckdb_client_startup.sql`, testados |

| Catálogo | O que é | Uso no ingestion |
| --- | --- | --- |
| `im` | em memória, pelo quack; catálogo em que a conexão abre | nenhum; nada é gravado nele |
| `dk` | DuckDB nativo, pelo quack (schema `dk.main`) | tabelas de trabalho e tabela conformada |
| `ora` | Oracle pela extensão `oracle` | tabelas `DI_*`, dicionário e comandos Oracle |
| `ora_bulk` | Oracle pelo `oraduck` (secret usado em `CONNECTION`) | `COPY` em direct path para a `_LOAD` |

Todo nome de tabela no SQL leva o catálogo (`dk.main.TABELA`, `ora.BDQ.TABELA`). Sem catálogo, o DuckDB usa `im`.

## 3. Termos e normas

| Conceito | Termo adotado | Referência |
| --- | --- | --- |
| Fase | estágio do ciclo de vida: Ingestion, Transformation, Serving; Orchestration para a execução | Reis & Housley (2022) |
| Etapa | gerúndio do componente de ETL: Extracting, Staging, Cleansing, Conforming, Loading; Reconciling para a conferência | Kimball & Caserta (2004); BCBS 239, princípio 3 |
| Passo | um `tar_target` por tabela, verbo + objeto em inglês e maiúsculas (`LOAD_STEP`); unidade de registro e retomada | ISO/IEC 11179-5; OpenLineage (job e run) |
| Unidade de registro e retomada | passo, identificado por `LOAD_STEP` (verbo + objeto, em inglês, maiúsculas) | ISO/IEC 11179-5 |
| Estado do passo | `START`, `COMPLETE`, `FAIL` | OpenLineage (run states) |
| Estado da execução | `RUNNING` (em aberto), `COMPLETE` | OpenLineage (run states) |
| Nome das tabelas de controle | `DI_LOAD_*` (domínio + escopo + objeto) | ISO/IEC 11179-5 |
| Identificador | UUIDv7, gerado pelo `uuidv7()` do DuckDB | RFC 9562 |
| Data de referência | primeiro dia do mês (`YYYY-MM-01`) | ISO 8601 |
| Instantes | `TIMESTAMP WITH TIME ZONE` | RFC 3339 |
| Linha rejeitada | não conformidade | ISO 9000:2015 |
| Tipos de validação | completude (NOT_NULL); exatidão sintática (DATA_TYPE, MAX_LENGTH, ENCODING); consistência (CHECK, PRIMARY_KEY) | ISO/IEC 25012 |
| Conferência de contagens | reconciliação | BCBS 239, princípio 3 |
| Nome qualificado | `catalogo.schema.tabela` (ex.: `dk.main.TST_CONTA_STAGE`) | ISO/IEC 9075 |
| Tag de template | `tag_` + snake_case em inglês | skill `padroes` |
| Telemetria | consumo de CPU e memória por passo | `autometric` no `targets` |

## 4. Estrutura e caminhos

```text
/soft/bdq/link/ufrgs/
├── gpc.ingestion/
│   ├── _Main.R             # acha o mes, aponta o store e executa o pipeline
│   ├── _targets.R          # pipeline: um tar_map com os passos de cada tabela
│   ├── docs/               # fluxograma do pipeline (Mermaid e PNG)
│   └── Funcoes/            # funcoes exclusivas do ingestion (prefixo Ingestion)
├── gpc.gerais/Funcoes/     # funcoes reutilizaveis por todos os projetos
└── gpc.templates/          # templates SQL (*.sql.template), lidos por TemplateRead()
```

| Item | Caminho ou regra |
| --- | --- |
| ZIPs de entrada | `/soft/bdq/data/Entrada/extratoresantigos/bdqvNN_YYYYMM01.zip` (NN = lote 01 ou 02) |
| Store do `targets` | `/soft/bdq/data/ufrgs/gpc.ingestion/YYYYMM` (um por mês) |
| Arquivos extraídos | `<store>/extract/` (removidos no fechamento) |
| Telemetria | `<store>/telemetry/` |
| Backup dos ZIPs | `/soft/bdq/backup/csv/YYYYMM01/` |
| Templates | `R_DIR_TEMPLATE` = `/soft/bdq/link/ufrgs/gpc.templates` |
| Oracle | tudo no schema `BDQ` |

**Regra de nomes de função**

| Padrão | Uso | Exemplo |
| --- | --- | --- |
| `Duckdb*` | genérica, executa na `DuckdbConnection()` | `DuckdbExecute()`, `DuckdbOracleExecute()` |
| Nome comum | genérica, sem conexão | `FileSha256()`, `TemplateRender()` |
| `Ingestion*` | exclusiva do ingestion; uma por passo | `IngestionExtractTxt()` |

As funções `Ingestion*` não abrem conexão. Quando precisam de SQL, chamam `Duckdb*`.

## 5. Data de referência

`IngestionFindReferenceDate()` decide o mês em `DI_LOAD_RUN`:

1. Execução em aberto (`RUNNING`): o mês dela. É uma reexecução.
2. Senão, última execução `COMPLETE`: o mês seguinte. Ex.: última `2026-11-01`, próxima `2026-12-01`.
3. Senão (nenhum registro): o mês mais antigo com ZIPs na entrada.

Os dois ZIPs do mês escolhido precisam estar na entrada. Se faltar algum, a execução para com aviso, sem abrir registro. ZIPs de meses posteriores ficam na entrada para as próximas execuções. Só existe uma execução em aberto por vez.

## 6. Fases, etapas e passos

A execução abre e fecha na fase Orchestration. Entre as duas, cada tabela passa pelas fases Ingestion, Transformation e Serving, cada uma com duas etapas de dois passos. Cada passo é um `tar_target` por tabela (`<passo>_<TABLE_CODE>`, em minúsculas) e uma função `Ingestion*`.

**Modos de carga** (`LOAD_MODE`): `APPEND` grava o retrato mensal em uma partição nova; `INCREMENTAL` insere só as chaves novas.

| Fase | Etapa | Passo (`LOAD_STEP`) | Função | Tarefa | Grava |
| --- | --- | --- | --- | --- | --- |
| Orchestration | Running | `START_RUN` | `IngestionStartRun()` | Abrir a execução do mês em `DI_LOAD_RUN`, ou reabrir a que está em aberto | `DI_LOAD_RUN` |
| Ingestion | Extracting | `EXTRACT_TXT` | `IngestionExtractTxt()` | Extrair o TXT do ZIP do lote; calcular hash e tamanho; recusar arquivo APPEND já carregado em outro mês | `extract/` |
| Ingestion | Extracting | `EXTRACT_LAYOUT` | `IngestionExtractLayout()` | Extrair o layout do ZIP do lote | `extract/` |
| Ingestion | Staging | `READ_LAYOUT` | `IngestionReadLayout()` | Ler as colunas, a ordem e as linhas declaradas no layout | store |
| Ingestion | Staging | `STAGE_TXT` | `IngestionStageTxt()` | Importar o TXT em `VARCHAR`, com o número da linha; reler em CP1252 as linhas rejeitadas por encoding; conferir R1 | `dk.main.<T>_STAGE` |
| Transformation | Cleansing | `CLEANSE_STAGE` | `IngestionCleanseStage()` | Higienizar e padronizar em `VARCHAR`: espaços, texto vazio como `NULL`, caracteres de controle | `dk.main.<T>_CLEAN` |
| Transformation | Cleansing | `READ_CONSTRAINTS` | `IngestionReadConstraints()` | Ler do dicionário Oracle os tipos, tamanhos, NOT NULL, CHECKs e a PK | store |
| Transformation | Conforming | `VALIDATE_STAGE` | `IngestionValidateStage()` | Aplicar as regras sobre a view tipada; gravar as não conformidades; conferir R2 | `dk.main.<T>_AUDIT`, `DI_LOAD_AUDIT` |
| Transformation | Conforming | `CONFORM_TABLE` | `IngestionConformTable()` | Gravar só as linhas sem `ERROR`, já com os tipos do Oracle | `dk.main.<T>` |
| Serving | Loading | `COPY_LOAD` | `IngestionCopyLoad()` | Preparar a `_LOAD` (criar se faltar, esvaziar) e copiar as linhas válidas em direct path (oraduck) | `BDQ.<T>_LOAD` |
| Serving | Loading | `INSERT_TABLE` | `IngestionInsertTable()` | APPEND: inserir se a partição do mês estiver vazia. INCREMENTAL: abrir a tabela para escrita e inserir só as chaves novas. Conferir R3 | `BDQ.<T>` |
| Serving | Reconciling | `RECONCILE_TABLE` | `IngestionReconcileTable()` | Conferir R4 (APPEND): inseridas = linhas da partição do mês | `DI_LOAD_MANIFEST` |
| Serving | Reconciling | `CLOSE_TABLE` | `IngestionCloseTable()` | Com a reconciliação aprovada: APPEND, renomear a partição e deixá-la `READ ONLY`; INCREMENTAL, tabela `READ ONLY`. Atualizar estatísticas; esvaziar a `_LOAD`; tabela concluída | `BDQ.<T>` |
| Orchestration | Running | `FINISH_RUN` | `IngestionFinishRun()` | Com todas as tabelas concluídas: fechar a execução como `COMPLETE`, mover os ZIPs para o backup, remover `extract/` e as tabelas de trabalho do `dk` | `DI_LOAD_RUN` |

`<T>` é o `TABLE_NAME`. `READ_CONSTRAINTS` depende só de `START_RUN` e roda em paralelo com a extração. `CLOSE_TABLE` vem depois de `RECONCILE_TABLE`: se a R4 falhar, a partição continua aberta para correção.

## 7. Erro e reexecução

**Registro de cada passo.** Todo passo de tabela roda dentro de `IngestionRunStep()`:

1. Antes: grava no manifesto da tabela `LOAD_STEP` = passo e `LOAD_STATUS` = `START`. Na primeira vez, cria o manifesto.
2. Executa o passo.
3. Sucesso: grava `COMPLETE` e as contagens devolvidas pelo passo, em uma única atualização.
4. Erro: grava `FAIL` e `ERROR_MESSAGE` e repassa o erro ao `targets`.

**Erro não para o processo.** O pipeline usa `tar_option_set(error = "trim")`: os passos em andamento terminam, os passos que dependem do que falhou não começam e as demais tabelas seguem. `FINISH_RUN` depende de todas as tabelas; com alguma em `FAIL`, ele não roda e a execução fica em aberto (`RUNNING`). Ao final, `_Main.R` lista as tabelas com `FAIL`, o passo e a mensagem.

**Reexecução.** Basta rodar `_Main.R` de novo. Com a execução em aberto, a data de referência é a mesma e o store do mês também. O `targets` pula os passos concluídos e começa cada tabela pelo passo que falhou. Exemplo: `HISTORICO_CLIENTE` falhou em `COPY_LOAD`; na reexecução, ela vai direto para `COPY_LOAD`.

**Passos que gravam fora do store podem ser repetidos.** Um erro pode ocorrer depois de uma gravação já confirmada:

| Passo | Como a repetição é segura |
| --- | --- |
| `EXTRACT_*`, `STAGE_TXT`, `CLEANSE_STAGE`, `CONFORM_TABLE` | sobrescrevem o arquivo ou a tabela de trabalho (`CREATE OR REPLACE`) |
| `VALIDATE_STAGE` | apaga a auditoria do manifesto antes de gravar |
| `COPY_LOAD` | esvazia a `_LOAD` antes do `COPY` |
| `INSERT_TABLE` | APPEND: partição do mês já com as linhas válidas é tratada como feita; com outra contagem, é erro. INCREMENTAL: só insere chaves ausentes |
| `CLOSE_TABLE` | renomeia a partição só se ainda não tiver o nome final; `READ ONLY` e estatísticas podem ser repetidos |

## 8. Modelo de controle

Quatro tabelas `DI_*` no Oracle (`BDQ`), com histórico completo.

```mermaid
erDiagram
  DI_LOAD_MAPPING ||--o{ DI_LOAD_MANIFEST : "TABLE_CODE"
  DI_LOAD_RUN ||--o{ DI_LOAD_MANIFEST : "1 por tabela"
  DI_LOAD_MANIFEST ||--o{ DI_LOAD_AUDIT : "0..n por linha"
```

| Tabela | Colunas |
| --- | --- |
| `DI_LOAD_MAPPING` | `TABLE_CODE` (PK), `TABLE_NAME`, `BATCH_NUM` (1 ou 2), `LOAD_MODE` (`APPEND` ou `INCREMENTAL`), `LIFECYCLE_STAGE` (`QUALIFIED`) |
| `DI_LOAD_RUN` | `ID_DI_LOAD_RUN` (PK, UUIDv7), `JOB_NAME`, `DATA_REFERENCIA`, `RUN_STATE` (`RUNNING`, `COMPLETE`), `STARTED_AT`, `ENDED_AT`, `EXECUTED_BY`, `HOST_NAME` |
| `DI_LOAD_MANIFEST` | `ID_DI_LOAD_MANIFEST` (PK, UUIDv7), `ID_DI_LOAD_RUN`, `TABLE_CODE`, `LOAD_MODE`, `DATA_REFERENCIA`, `SOURCE_ZIP`, `SOURCE_FILE`, `FILE_SHA256` (índice), `FILE_SIZE_BYTES`, `DECLARED_ROW_COUNT`, `TOTAL_ROW_COUNT`, `VALID_ROW_COUNT`, `REJECTED_ROW_COUNT`, `INSERTED_ROW_COUNT`, `EXISTING_ROW_COUNT`, `LOAD_STEP`, `LOAD_STATUS` (`START`, `COMPLETE`, `FAIL`), `ERROR_MESSAGE`, `CREATED_AT`, `UPDATED_AT`; único (`ID_DI_LOAD_RUN`, `TABLE_CODE`) |
| `DI_LOAD_AUDIT` | PK (`ID_DI_LOAD_MANIFEST`, `LINE_NUMBER`, `CONSTRAINT_NAME`), `CONSTRAINT_TYPE`, `SEVERITY` (`ERROR` rejeita a linha; `WARNING` só registra), `COLUMN_NAME`, `OBSERVED_VALUE`, `AUDITED_AT` |

**Regras**

- `DI_LOAD_MAPPING` lista as tabelas do processo. Incluir uma tabela é inserir uma linha, com a tabela já existente no Oracle e o TXT e o layout no ZIP do lote, localizados pelo `TABLE_CODE`.
- Tabela concluída: `LOAD_STEP` = `CLOSE_TABLE` e `LOAD_STATUS` = `COMPLETE`.
- Reconciliação: R1 declaradas = lidas (`STAGE_TXT`); R2 lidas = válidas + rejeitadas (`VALIDATE_STAGE`); R3 válidas = inseridas + existentes, com existentes = 0 em APPEND (`INSERT_TABLE`); R4 inseridas = `COUNT(*)` da partição do mês (`RECONCILE_TABLE`, só APPEND). R1 a R3 são CHECKs da tabela; R4 é consulta. Diferença é erro do passo.
- A auditoria guarda só a referência ao manifesto; tabela, arquivo e data vêm pela junção.
- PK duplicada: a primeira ocorrência (menor linha) entra; as seguintes são rejeitadas.
- Coluna a mais no TXT, em relação ao Oracle, é descartada, com `WARNING` em `DI_LOAD_AUDIT`.
- Restrições sintéticas: `NN_` (NOT NULL), `DT_` (tipo), `ML_` (tamanho), `EN_` (encoding), seguidos de `<TABELA>_<COLUNA>`.

**Tipos, uma regra para cada**

| Conteúdo | DuckDB | Oracle |
| --- | --- | --- |
| Identificador | `UUID` | `VARCHAR2(36)` |
| Domínio fechado | `VARCHAR` + CHECK | `VARCHAR2` + CHECK |
| Contagem | `BIGINT` | `NUMBER(19)` |
| Instante | `TIMESTAMPTZ` | `TIMESTAMP WITH TIME ZONE` |

## 9. Templates SQL (`gpc.templates`)

Cada template faz uma ação, com cabeçalho roxy2 entre `/*` e `*/` (removido por `TemplateRead()`) e comentários sem acentos. `TemplateRender()` lê o template e troca as tags `{{tag_*}}`.

- **`duckdb_*`**: SQL do DuckDB, com o catálogo no nome das tabelas. Roda por `DuckdbExecute()` ou `DuckdbGetQuery()`.
- **`oracle_*`**: SQL nativo do Oracle, com um único comando sem `;` final ou um único bloco PL/SQL. Roda por `DuckdbOracleExecute()` (comandos) ou `DuckdbOracleQuery()` (consultas).

| Template | Passo | Faz | Tags |
| --- | --- | --- | --- |
| `duckdb_select_DI_LOAD_MAPPING` | `_targets.R` | lê `ora.BDQ.DI_LOAD_MAPPING` com `LIFECYCLE_STAGE = 'QUALIFIED'` | nenhuma |
| `duckdb_select_DI_LOAD_RUN_LAST` | `_Main.R` | lê a última execução (em aberto ou `COMPLETE`) | nenhuma |
| `duckdb_insert_DI_LOAD_RUN` | `START_RUN` | abre a execução | `tag_run_id`, `tag_data_reference_date` |
| `oracle_update_DI_LOAD_RUN` | `FINISH_RUN` | fecha a execução como `COMPLETE` | `tag_run_id` |
| `oracle_merge_DI_LOAD_MANIFEST` | todos | cria ou atualiza o manifesto no início do passo (`START`) | `tag_manifest_id`, `tag_run_id`, `tag_table_code`, `tag_load_mode`, `tag_data_reference_date`, `tag_load_step` |
| `oracle_update_DI_LOAD_MANIFEST` | todos | grava o estado final do passo e as contagens | `tag_run_id`, `tag_table_code`, `tag_set_clause` |
| `duckdb_select_DI_LOAD_MANIFEST_HASH` | `EXTRACT_TXT` | procura o hash em manifestos concluídos de outros meses | `tag_table_code`, `tag_file_sha256` |
| `duckdb_read_LAYOUT_FILE` | `READ_LAYOUT` | lê o layout extraído | `tag_layout_file_path` |
| `duckdb_create_TABLE_STAGE` | `STAGE_TXT` | `read_csv` do TXT extraído, tudo `VARCHAR`, com `store_rejects` e `LINE_NUMBER` | `tag_txt_file_path`, `tag_column_definitions`, `tag_table_stage_name` |
| `duckdb_insert_TABLE_STAGE_FALLBACK` | `STAGE_TXT` | relê em CP1252 as linhas rejeitadas por encoding | as do stage + `tag_scan_id` |
| `duckdb_create_TABLE_CLEAN` | `CLEANSE_STAGE` | higieniza e padroniza em `VARCHAR` | `tag_table_stage_name`, `tag_table_clean_name`, `tag_column_expressions` |
| `oracle_select_TABLE_CONSTRAINTS` | `READ_CONSTRAINTS` | dicionário: colunas, tipos, tamanhos, NOT NULL, CHECKs e PK | `tag_table_name` |
| `duckdb_create_TABLE_TYPED` | `VALIDATE_STAGE` | view `<T>_TYPED` com `TRY_CAST` pelo tipo do Oracle | `tag_table_clean_name`, `tag_table_typed_name`, `tag_column_expressions` |
| `duckdb_create_TABLE_AUDIT` | `VALIDATE_STAGE` | cria `<T>_AUDIT` vazia | `tag_table_audit_name` |
| `duckdb_insert_TABLE_AUDIT_RULE` | `VALIDATE_STAGE` | grava as linhas que violam um predicado | `tag_table_audit_name`, `tag_table_typed_name`, `tag_constraint_name`, `tag_constraint_type`, `tag_severity`, `tag_column_name`, `tag_violation_condition` |
| `duckdb_insert_TABLE_AUDIT_PRIMARY_KEY` | `VALIDATE_STAGE` | grava as duplicatas de PK a partir da segunda ocorrência | `tag_table_audit_name`, `tag_table_typed_name`, `tag_primary_key_columns` |
| `oracle_delete_DI_LOAD_AUDIT` | `VALIDATE_STAGE` | apaga a auditoria do manifesto | `tag_manifest_id` |
| `duckdb_insert_DI_LOAD_AUDIT` | `VALIDATE_STAGE` | copia `<T>_AUDIT` para `ora.BDQ.DI_LOAD_AUDIT` em um único `INSERT` | `tag_table_audit_name`, `tag_manifest_id` |
| `duckdb_create_TABLE_CONFORMED` | `CONFORM_TABLE` | `dk.main.<T>` com as linhas sem `ERROR` | `tag_table_name`, `tag_table_typed_name`, `tag_table_audit_name`, `tag_column_names` |
| `oracle_prepare_TABLE_LOAD` | `COPY_LOAD`, `CLOSE_TABLE` | bloco PL/SQL: cria a `_LOAD` sem índices se faltar; esvazia | `tag_table_name`, `tag_table_load_name` |
| `duckdb_copy_TABLE_LOAD` | `COPY_LOAD` | `COPY (SELECT …) TO 'BDQ.<T>_LOAD' (FORMAT ORADUCK, CONNECTION 'ora_bulk')` | `tag_table_name`, `tag_column_expressions`, `tag_table_load_name` |
| `oracle_select_PARTITION_COUNT` | `INSERT_TABLE`, `RECONCILE_TABLE` | `COUNT(*)` da partição do mês | `tag_table_name`, `tag_data_reference_date` |
| `oracle_alter_TABLE_READ_WRITE` | `INSERT_TABLE` | INCREMENTAL: abre a tabela para escrita | `tag_table_name` |
| `oracle_insert_TABLE_APPEND` | `INSERT_TABLE` | `INSERT /*+ APPEND */` da `_LOAD` | `tag_table_name`, `tag_table_load_name`, `tag_column_names` |
| `oracle_insert_TABLE_INCREMENTAL` | `INSERT_TABLE` | `INSERT /*+ APPEND */ … WHERE NOT EXISTS` pela PK | as do APPEND + `tag_primary_key_columns` |
| `oracle_alter_PARTITION_READ_ONLY` | `CLOSE_TABLE` | bloco PL/SQL: renomeia a partição do mês se preciso e a deixa `READ ONLY` | `tag_table_name`, `tag_partition_name`, `tag_data_reference_date` |
| `oracle_alter_TABLE_READ_ONLY` | `CLOSE_TABLE` | INCREMENTAL: fecha a tabela para escrita | `tag_table_name` |
| `oracle_gather_TABLE_STATS` | `CLOSE_TABLE` | bloco PL/SQL de estatísticas da partição ou da tabela | `tag_table_name`, `tag_partition_name` |
| `duckdb_drop_TABLE_WORK` | `FINISH_RUN` | remove `_STAGE`, `_CLEAN`, `_AUDIT` e `_TYPED` do `dk` | `tag_table_name` |
| `oracle_create_DI_LOAD_TABLES` | instalação | as quatro `DI_*`; executado uma vez, fora do pipeline | nenhuma |

A partição do mês se chama `P_<TABELA>_DATA_REFERENCIA_YYYYMM01`; a data entra como `DATE 'YYYY-MM-01'`.

## 10. Funções R

Uma função por arquivo, cabeçalho roxygen2 completo, sem `for`, sem função nomeada dentro de função. As funções de passo estão na seção 6.

**`gpc.gerais/Funcoes`: existentes** (testadas no servidor; o ingestion só as chama)

| Função | Faz | Devolve |
| --- | --- | --- |
| `DuckdbConnection()` | Conexão ativa com o DuckDB e os catálogos `im`, `dk`, `ora` e `ora_bulk` | conexão |
| `DuckdbExecute(querySQL)` | `DBI::dbExecute(DuckdbConnection(), querySQL)` | nada |
| `DuckdbGetQuery(querySQL)` | `DBI::dbGetQuery(DuckdbConnection(), querySQL)` | data frame |
| `TemplateRead()` | Lê um template | texto |
| `TemplateRender()` | Lê o template pela `TemplateRead()` e troca as tags `{{tag_*}}` | SQL pronto |

**`gpc.gerais/Funcoes`: novas**

| Função | Faz | Devolve |
| --- | --- | --- |
| `DuckdbOracleExecute(querySQL)` | Comando ou bloco PL/SQL no Oracle por `oracle_execute('ora', …)`, com as aspas simples dobradas | linhas afetadas |
| `DuckdbOracleQuery(querySQL)` | Consulta nativa no Oracle por `oracle_query('ora', …)`, com as aspas simples dobradas | data frame |
| `FileSha256()` | SHA-256 de um arquivo | texto de 64 caracteres |
| `LogNodeRun()` | Envolve cada passo (via `tar_hook_outer()`) com a telemetria; no `on.exit()`, chama `log_stop()` | resultado do passo |

**`gpc.ingestion/Funcoes`: orquestração**

| Função | Faz | Devolve |
| --- | --- | --- |
| `IngestionFindReferenceDate()` | Decide o mês pela regra da seção 5 e confere os dois ZIPs | data `YYYY-MM-01` |
| `IngestionRunStep()` | Registra início, fim ou erro de um passo no manifesto (seção 7) | resultado do passo |

## 11. Pipeline `targets` e telemetria

`_Main.R`:

1. `IngestionFindReferenceDate()`.
2. Aponta o store para `/soft/bdq/data/ufrgs/gpc.ingestion/YYYYMM` e passa a data ao pipeline.
3. `targets::tar_make()`.
4. Lista as tabelas com `FAIL` (passo e mensagem) ou informa a execução `COMPLETE`.

`_targets.R`:

- `tar_option_set(error = "trim")`.
- Lê `DI_LOAD_MAPPING` e monta um `tar_map()` com os passos de cada tabela, em ordem.
- Cada passo de tabela é `IngestionRunStep(<LOAD_STEP>, <função do passo>)`.
- `EXTRACT_TXT` e `EXTRACT_LAYOUT` usam `format = "file"`: se o arquivo extraído sumir, o passo é refeito.
- `FINISH_RUN` usa `tar_combine()` sobre todos os `CLOSE_TABLE`.

```mermaid
flowchart LR
  R[start_run] --> X1[extract_txt] --> X2[extract_layout] --> X3[read_layout] --> X4[stage_txt]
  X4 --> V1[cleanse_stage]
  R --> V2[read_constraints]
  V1 --> V3[validate_stage]
  V2 --> V3
  V3 --> V4[conform_table] --> C1[copy_load] --> C2[insert_table] --> C3[reconcile_table] --> C4[close_table]
  C4 --> F[finish_run]
```

Os passos entre `start_run` e `finish_run` se repetem por tabela. O fluxo detalhado está em `docs/fluxo_ingestion.mmd`.

**Telemetria:** o `tar_hook_outer()` envolve cada passo em `LogNodeRun()`. Um arquivo por passo em `<store>/telemetry/<passo>_<AAAAMMDD_HHMMSS>.log`, com intervalo de 1 segundo e o nome do passo em cada linha. O `on.exit()` grava mesmo se o passo falhar. Sem o pacote `autometric`, a execução para com erro. Passo com menos de 1 segundo não gera linhas.

## 12. Comportamento das extensões Oracle

Confirmado no código-fonte da [extensão oracle](https://github.com/cofin/duckdb-oracle) e do [oraduck](https://github.com/hugues31/oraduck).

**Extensão `oracle` (`ora`)**

- `oracle_execute('ora', '<comando>')` roda um comando ou um bloco PL/SQL no Oracle. Recusa `SELECT`. Faz commit a cada chamada.
- `oracle_query('ora', '<consulta>')` roda um `SELECT` nativo e devolve o resultado ao DuckDB.
- O comando vai como texto entre aspas simples: as aspas simples de dentro são dobradas.
- Pelo catálogo, `SELECT` e `INSERT` em `ora.BDQ.*` funcionam; `UPDATE` e `DELETE` não. Por isso as atualizações do manifesto e da execução usam `oracle_execute`.
- `INSERT` pelo catálogo é atômico por comando e não roda dentro de transação explícita do DuckDB.

**`oraduck` (`ora_bulk`)**

- `COPY (SELECT …) TO '<SCHEMA>.<TABELA>' (FORMAT ORADUCK, CONNECTION 'ora_bulk')` carrega em direct path. O número de sessões Oracle segue o `threads` do DuckDB.
- A tabela de destino precisa existir e não pode ter índice; por isso a `_LOAD` não tem índice.
- Uma linha inválida derruba o `COPY` inteiro e nada fica visível antes do fim. A validação no DuckDB vem antes.
- Texto vazio vira `NULL`. Tipos aceitos: inteiros, `DECIMAL`, `DOUBLE`, `VARCHAR`, `DATE` e `TIMESTAMP`. `UUID` e `TIMESTAMPTZ` precisam de `CAST`.
