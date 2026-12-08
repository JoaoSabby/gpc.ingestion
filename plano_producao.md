# gpc.ingestion: Plano de produção

Versão 5.0 · 08/12/2026

## 1. Objetivo e escopo

O `gpc.ingestion` carrega mensalmente no Oracle (schema `BDQ`) duas origens, passando por stage e validação no DuckDB:

- **DBC:** os TXT dos dois ZIPs mensais (`bdqv01` e `bdqv02`), cada um com TXT e layout.
- **Appendix:** tabelas de outras origens (JSON, Excel, YAML ou CSV), como a tabela do BACEN sobre modalidades de crédito. Não vêm de ZIP.

O `targets` guarda o histórico de execução, o hash das funções e a telemetria. O Oracle guarda só o que a carga precisa para auditoria de dados.

**Fora do escopo:** reprocessamento, recarga de tabela individual, coluna nova no TXT, colunas derivadas, versionamento de tabela e exportação de linhagem.

**Princípios**

- **Regra fundamental:** processo enxuto e intuitivo, organizado em fases, etapas e passos encadeados de forma harmônica, com um fluxo que se explica sozinho. Robusto, seguro e eficiente: importação rápida, preparada para interrupções e reiniciável sem prejuízo.
- Escopo enxuto: uma regra para cada coisa.
- Cadastro dirige o fluxo: um arquivo YAML por tabela. A única exceção é a função de leitura de cada appendix, porque cada fonte tem formato próprio.
- SQL curto, um template por passo. O R só orquestra.
- Todo SQL roda pela `DuckdbConnection()`. O Oracle é acessado pelos catálogos `ora` e `ora_bulk`. O projeto não usa `ConexaoDB()`.
- Toda etapa que grava fora do store é idempotente: consulta o manifesto antes de agir e, se o passo já foi feito, só devolve o recibo.
- Funções reutilizáveis ficam em `gpc.gerais/Funcoes`. Funções exclusivas do ingestion começam com `Ingestion`.
- Nenhum nome do banco em objetos, código ou dados de teste.

## 2. Ambiente de destino

O servidor de produção recebe o projeto só por `git clone`. A execução não instala nem baixa nada: o servidor não tem acesso à internet, exceto ao GitHub.

| Item | Estado no servidor |
| --- | --- |
| R | 4.6.1 com todos os pacotes usados (`targets`, `autometric`, `duckdb`, `DBI`, `digest`, `yaml`, `glue`, `fs`), compilados com Intel oneAPI 2026.2.1 (`-march=cascadelake -mtune=cascadelake -O3`) |
| DuckDB | 2.0.1 com as extensões `oracle`, `oraduck`, `zipfs`, `encodings`, `excel` e `json`, compiladas da mesma forma |
| Servidor quack | em funcionamento, com os catálogos abaixo |
| `gpc.gerais` | `DuckdbConnection()`, `DuckdbExecute()`, `DuckdbGetQuery()`, `TemplateRead()`, `TemplateRender()` e `duckdb_client_startup.sql`, testados |

**Catálogos da `DuckdbConnection()`**

| Catálogo | O que é | Uso no ingestion |
| --- | --- | --- |
| `im` | em memória, pelo quack; catálogo em que a conexão abre | nenhum; nada é gravado nele |
| `dk` | DuckDB nativo, pelo quack (schema `dk.main`) | stage, view tipada e espelho |
| `ora` | Oracle pela extensão `oracle` | tabelas `DI_*`, dicionário e comandos Oracle |
| `ora_bulk` | Oracle pela extensão `oraduck` (secret usado em `CONNECTION`) | `COPY` em direct path para a `_LOAD` |

Todo nome de tabela no SQL leva o catálogo (`dk.main.TABELA`, `ora.BDQ.TABELA`). Sem catálogo, o DuckDB usa `im`.

## 3. Termos e normas

| Conceito | Termo adotado | Referência |
| --- | --- | --- |
| Nome das tabelas de controle | `DI_LOAD_*` (domínio + escopo + objeto) | ISO/IEC 11179-5 |
| Origem DBC | TXT com layout, dentro dos ZIPs mensais | convenção do projeto |
| Appendix | tabela de referência de outra origem (JSON, Excel, YAML, CSV), sem ZIP | convenção do projeto |
| Cadastro da tabela | arquivo YAML em `cadastro/` | convenção do projeto |
| Identificador de execução | UUIDv7 | RFC 9562 |
| Instantes | `TIMESTAMP WITH TIME ZONE` | RFC 3339 |
| Estado da carga | `LOAD_STATUS` (seção 6) | convenção do projeto |
| Linha rejeitada | não conformidade | ISO 9000:2015 |
| Tipos de validação | completude (NOT_NULL); exatidão sintática (DATA_TYPE, MAX_LENGTH); consistência (CHECK, PRIMARY_KEY) | ISO/IEC 25012 |
| Conferência de contagens | reconciliação | BCBS 239, princípio 3 |
| Fases | extração, validação, carga | Kimball & Caserta (2004) |
| Nome qualificado | `catalogo.schema.tabela` (ex.: `dk.main.TST_CONTA_STAGE`) | ISO/IEC 9075 |
| Tag de template | `tag_` + snake_case em inglês, com o termo padrão do caso | skill `padroes` |
| Telemetria | registro de consumo de CPU e memória por node | `autometric` no `targets` |

## 4. Estrutura e caminhos

```text
/soft/bdq/link/ufrgs/
├── gpc.ingestion/
│   ├── _Main.R             # dispara a carga mensal
│   ├── _targets.R          # pipeline (tar_map para DBC; ls() para appendix)
│   ├── cadastro/           # um YAML por tabela (fonte única de definição)
│   ├── docs/               # fluxograma do pipeline (Mermaid e PNG)
│   └── Funcoes/            # funções exclusivas do ingestion (prefixo Ingestion)
├── gpc.gerais/Funcoes/     # funções reutilizáveis por todos os projetos
└── gpc.templates/          # templates SQL (*.sql.template), lidos por TemplateRead()
```

**Regra de nomes de função**

| Padrão | Uso | Exemplo |
| --- | --- | --- |
| `Duckdb*` | genérica, executa na `DuckdbConnection()` | `DuckdbExecute()`, `DuckdbGetQuery()`, `DuckdbOracleExecute()` |
| Nome comum | genérica, sem conexão | `FileSha256()`, `TemplateRead()` |
| `Ingestion*` | exclusiva do ingestion | `IngestionStageDbcFile()` |
| `IngestionAppendix*` | leitura de uma fonte appendix | `IngestionAppendixBacenModalidadesCredito()` |

As funções `Ingestion*` não abrem conexão. Quando precisam de SQL, chamam `Duckdb*`, cujo nome diz a conexão.

| Item | Caminho ou regra |
| --- | --- |
| ZIPs de entrada | `/soft/bdq/data/Entrada/extratoresantigos/bdqvNN_YYYYMM01.zip` (NN = lote 01 ou 02) |
| Appendix de entrada | `/soft/bdq/data/Entrada/extratoresantigos/appendix/` |
| Nome do arquivo appendix | `<origem>_<assunto>_<especifico>.<ext>`, minúsculas. Ex.: `bacen_taxonomia_modalidades_credito.xlsx` |
| Store do `targets` | `/soft/bdq/data/ufrgs/gpc.ingestion/YYYYMM` (um por mês) |
| Telemetria | `/soft/bdq/data/ufrgs/gpc.ingestion/YYYYMM/telemetry/` (dentro do store) |
| Backup dos ZIPs | `/soft/bdq/backup/csv/YYYYMM01/` |
| Templates | `R_DIR_TEMPLATE` = `/soft/bdq/link/ufrgs/gpc.templates` |
| Oracle | tudo no schema `BDQ` |

## 5. Cadastro da tabela (YAML)

Cada tabela tem um arquivo em `cadastro/<table_code>.yaml`. Ele é a definição vigente. Mudança de layout ou de estrutura gera uma nova versão do arquivo e uma linha de decisão em `source.decision`, quando a origem for reunião.

```yaml
table_code: bcb_modalidade_credito
table_name: BACEN_TAXONOMIA_MODALIDADES_CREDITO   # derivado do nome do arquivo, em maiúsculas
source:
  origin: APPENDIX                                 # DBC ou APPENDIX
  format: XLSX                                     # TXT, CSV, JSON, XLSX ou YAML
  url: https://www.bcb.gov.br/exemplo/modalidades  # simulado; origem pública do dado
  decision: null                                   # ata da reunião, quando a origem for reunião
  sheet: Modalidades
  header_row: 1
  function: IngestionAppendixBacenModalidadesCredito
load_mode: MERGE                                   # APPEND ou MERGE
primary_key: [COD_MODALIDADE]
checks:
  not_null: [COD_MODALIDADE, DESC_MODALIDADE]
  max_length: {DESC_MODALIDADE: 120}
  allowed_values: {SITUACAO: ["A", "I"]}
columns:
  - {source: "Código", name: COD_MODALIDADE, type: NUMBER(4), nullable: false}
  - {source: "Descrição", name: DESC_MODALIDADE, type: VARCHAR2(120), nullable: false}
  - {source: "Situação", name: SITUACAO, type: VARCHAR2(1), nullable: false}
```

**Regras do cadastro**

- Códigos de domínio entre aspas (`"A"`, `"I"`). A validação rejeita booleano em campo de domínio, para evitar a leitura de `S` e `N` como verdadeiro e falso no YAML 1.1.
- Tabelas DBC: `origin: DBC`, com `format: TXT` e lote obrigatório (`bdqv01` ou `bdqv02`).
- `load_mode: APPEND` só com `DATA_REFERENCIA`. Appendix usa `MERGE`.
- `IngestionReadContracts()` lê os YAML, valida e grava o último contrato em `DI_LOAD_MAPPING.TABLE_CONTRACT` (JSON).

## 6. Modelo de controle

Três tabelas `DI_*` ficam só no Oracle (`BDQ`), com histórico completo. Não há espelho no DuckDB. O `targets` guarda a execução e o hash das funções; o Oracle guarda o que a carga precisa para auditoria.

```mermaid
erDiagram
  DI_LOAD_MAPPING ||--o{ DI_LOAD_MANIFEST : "TABLE_CODE"
  DI_LOAD_RUN ||--o{ DI_LOAD_MANIFEST : "1 por arquivo ou fonte"
  DI_LOAD_MANIFEST ||--o{ DI_LOAD_AUDIT : "0..n por linha"
```

| Tabela | Colunas |
| --- | --- |
| `DI_LOAD_MAPPING` | `TABLE_CODE` (PK), `TABLE_NAME`, `TABLE_CONTRACT` (JSON, última definição do YAML), `LOAD_MODE`, `LIFECYCLE_STAGE` (`QUALIFIED`) |
| `DI_LOAD_RUN` | `ID_DI_LOAD_RUN` (PK, UUIDv7), `JOB_NAME`, `RUN_TYPE` (`REGULAR`), `DATA_REFERENCIA`, `RUN_STATE`, `STARTED_AT`, `ENDED_AT`, `EXECUTED_BY`, `HOST_NAME`, `ERROR_MESSAGE` |
| `DI_LOAD_MANIFEST` | `ID_DI_LOAD_MANIFEST` (PK, UUIDv7), `ID_DI_LOAD_RUN`, `TABLE_CODE`, `LOAD_MODE`, `DATA_REFERENCIA` (nulo para appendix), `SOURCE_NAME`, `SOURCE_PATH`, `SOURCE_URI`, `FILE_SHA256` (índice), `FILE_SIZE_BYTES`, `DECLARED_ROW_COUNT`, `TOTAL_ROW_COUNT`, `VALID_ROW_COUNT`, `REJECTED_ROW_COUNT`, `INSERTED_ROW_COUNT`, `EXISTING_ROW_COUNT`, `LOAD_STATUS`, `ORIGINAL_ID_DI_LOAD_MANIFEST`, `WARNING_MESSAGE`, `ERROR_MESSAGE`, `DUCKDB_LOADED_AT`, `ORACLE_LOADED_AT`, `CREATED_AT`, `UPDATED_AT` |
| `DI_LOAD_AUDIT` | PK (`ID_DI_LOAD_MANIFEST`, `LINE_NUMBER`, `CONSTRAINT_NAME`), `CONSTRAINT_TYPE`, `SEVERITY` (`ERROR` rejeita a linha; `WARNING` só registra), `COLUMN_NAME`, `OBSERVED_VALUE`, `AUDITED_AT` |

**Regras do manifesto**

- `LOAD_STATUS`: `STAGED` → `DUCKDB_LOADED` → `ORACLE_LOADED`. Também pode ser `SKIPPED_UNCHANGED` (MERGE com hash já carregado; exige `ORIGINAL_ID_DI_LOAD_MANIFEST`) ou `FAILED` (exige `ERROR_MESSAGE`).
- Reinício: o manifesto da tabela na execução corrente é localizado por `ID_DI_LOAD_RUN` e `TABLE_CODE`. Se existir, o passo já feito só devolve o recibo.
- Hash: sem manifesto na execução corrente, a busca histórica por `TABLE_CODE` e `FILE_SHA256` em manifestos `ORACLE_LOADED` decide. MERGE com hash encontrado: `SKIPPED_UNCHANGED`, com `ORIGINAL_ID_DI_LOAD_MANIFEST`. APPEND com hash encontrado: `FAILED`, a execução para e avisa.
- Reconciliação: R1 declaradas = lidas; R2 lidas = válidas + rejeitadas; R3 válidas = inseridas + existentes (existentes = 0 em APPEND); R4, após o commit, inseridas = `COUNT(*)` da partição do mês no Oracle. R1 a R3 são CHECKs da tabela; R4 é consulta. Appendix (MERGE) confere a contagem da tabela inteira.
- A auditoria guarda só a referência ao manifesto; tabela, arquivo e data vêm pela junção.
- PK duplicada: a primeira ocorrência (menor linha) entra; as seguintes são rejeitadas.
- Coluna nova na fonte é descartada, com aviso em `DI_LOAD_AUDIT`.
- Restrições sintéticas: `NN_` (NOT NULL), `DT_` (tipo), `ML_` (tamanho), `EN_` (encoding), seguidos de `<TABELA>_<COLUNA>`.

**Tipos, uma regra para cada**

| Conteúdo | DuckDB | Oracle |
| --- | --- | --- |
| Identificador | `UUID` | `VARCHAR2(36)` |
| Domínio fechado | `VARCHAR` + CHECK | `VARCHAR2` + CHECK |
| JSON | `JSON` | `BLOB` + `IS JSON` |
| Contagem | `BIGINT` | `NUMBER(19)` |
| Instante | `TIMESTAMPTZ` | `TIMESTAMP WITH TIME ZONE` |

## 7. Padrão das tabelas Oracle

Regras de partição e compressão, na ordem:

1. Partição `RANGE` `INTERVAL` mensal em `DATA_REFERENCIA` somente quando a tabela tem essa coluna.
2. Subpartição `HASH (SEQUENCIA_CLIENTE)` com 16 subpartições somente quando a tabela tem também `SEQUENCIA_CLIENTE`.
3. Partição inicial `P_<TABELA>_DATA_REFERENCIA_LEGACY VALUES LESS THAN (DATE '2000-01-01')`, com data fixa.
4. `ROW STORE COMPRESS ADVANCED` em toda tabela.
5. `STORAGE` igual para tabela e índice, como no DDL de referência (`CONTA_BANRISUL`).
6. Tablespace de tabela `BDQ_001_DUUD`; tablespace de índice `BDQ_001_IUUB`.
7. PK com índice `GLOBAL` quando a tabela é particionada.
8. Tabela com `DATA_REFERENCIA`: partição renomeada para `P_<TABELA>_DATA_REFERENCIA_YYYYMM01` e `READ ONLY` após a carga.
9. Tabela MERGE: `READ WRITE` durante a carga, `READ ONLY` depois.

O template de create table mantém as cláusulas declaradas no DDL de referência. Variáveis do template: `tag_table_name`, `tag_columns`, `tag_columns_pk`, `tag_partition_clause`.

## 8. Templates SQL (`gpc.templates`)

Cada template faz um passo, com cabeçalho roxy2 entre `/*` e `*/` (removido por `TemplateRead()`) e comentários sem acentos. `TemplateRender()` lê o template e troca as tags `{{tag_*}}`; o texto pronto vai para a função `Duckdb*` do passo.

**Padrão de tags:** `tag_` + snake_case em inglês.

- **`duckdb_*.sql.template`**: SQL do DuckDB, sempre com o catálogo no nome das tabelas. Roda por `DuckdbExecute()` ou `DuckdbGetQuery()`.
- **`oracle_*.sql.template`**: SQL nativo do Oracle, com um único comando sem `;` final, ou um único bloco PL/SQL terminado em `END;`. Roda por `DuckdbOracleExecute()` (comandos) ou `DuckdbOracleQuery()` (consultas).

**`duckdb_*.sql.template`**

**`duckdb_read_LAYOUT_FILE.sql.template`**: lê o layout dentro do ZIP.

| Tag | Substitui |
| --- | --- |
| `{{tag_zip_file_path}}` | caminho do ZIP |
| `{{tag_layout_file_name}}` | nome do layout dentro do ZIP |

**`duckdb_create_TABLE_STAGE.sql.template`**: `read_csv` do TXT dentro do ZIP, tudo `VARCHAR`, com `store_rejects`, gravando `<TABELA>_STAGE` com `LINE_NUMBER`.

| Tag | Substitui |
| --- | --- |
| `{{tag_zip_file_path}}` | caminho do ZIP |
| `{{tag_txt_file_name}}` | nome do TXT dentro do ZIP |
| `{{tag_column_definitions}}` | lista `"NOME" VARCHAR` do layout |
| `{{tag_table_stage_name}}` | nome qualificado do stage |

**`duckdb_insert_TABLE_STAGE_FALLBACK.sql.template`**: relê em CP1252 só as linhas rejeitadas por encoding e as insere no stage.

| Tag | Substitui |
| --- | --- |
| `{{tag_zip_file_path}}` | caminho do ZIP |
| `{{tag_txt_file_name}}` | nome do TXT |
| `{{tag_column_definitions}}` | mesma lista do stage |
| `{{tag_table_stage_name}}` | nome qualificado do stage |
| `{{tag_scan_id}}` | leitura que gerou as rejeições (`store_rejects`) |

**`duckdb_create_TABLE_STAGE_FROM_FILE.sql.template`**: stage de appendix, com a função de leitura do formato (`read_csv`, `read_json`, `read_xlsx`) e todas as colunas em `VARCHAR` já com o nome do Oracle.

| Tag | Substitui |
| --- | --- |
| `{{tag_read_expression}}` | chamada de leitura, ex.: `read_xlsx('/caminho/arquivo.xlsx')` |
| `{{tag_column_expressions}}` | `CAST("origem" AS VARCHAR) AS "NOME_ORACLE"` |
| `{{tag_table_stage_name}}` | nome qualificado do stage |

**`duckdb_create_TABLE_TYPED.sql.template`**: view `<TABELA>_TYPED`, com tratamento de texto e cast pelo tipo do Oracle.

| Tag | Substitui |
| --- | --- |
| `{{tag_table_name}}` | nome da tabela |
| `{{tag_table_stage_name}}` | nome qualificado do stage |
| `{{tag_column_expressions}}` | tratamento e cast de cada coluna |

**`duckdb_insert_DI_LOAD_AUDIT_RULE.sql.template`**: grava as linhas que violam um predicado (CHECK, NOT NULL, tipo, tamanho).

| Tag | Substitui |
| --- | --- |
| `{{tag_table_stage_name}}` | nome qualificado do stage |
| `{{tag_manifest_id}}` | `ID_DI_LOAD_MANIFEST` |
| `{{tag_constraint_name}}` | nome da restrição sintética |
| `{{tag_constraint_type}}` | `NOT_NULL`, `DATA_TYPE`, `MAX_LENGTH` ou `CHECK` |
| `{{tag_column_name}}` | coluna verificada |
| `{{tag_violation_condition}}` | predicado que a linha viola |

**`duckdb_insert_DI_LOAD_AUDIT_PRIMARY_KEY.sql.template`**: grava as duplicatas de PK a partir da segunda ocorrência.

| Tag | Substitui |
| --- | --- |
| `{{tag_table_stage_name}}` | nome qualificado do stage |
| `{{tag_manifest_id}}` | `ID_DI_LOAD_MANIFEST` |
| `{{tag_primary_key_columns}}` | colunas da PK, separadas por vírgula |

**`duckdb_create_TABLE_MIRROR.sql.template`**: cria `dk.main.<TABELA>` se faltar, faz `TRUNCATE` e insere só as linhas sem `ERROR`.

| Tag | Substitui |
| --- | --- |
| `{{tag_table_name}}` | nome da tabela |
| `{{tag_table_stage_name}}` | nome qualificado do stage |
| `{{tag_column_names}}` | colunas não virtuais |

**`duckdb_copy_TABLE_ORA_BULK.sql.template`**: `COPY (SELECT … FROM dk.main.<TABELA>) TO '<SCHEMA>.<TABELA>_LOAD' (FORMAT ORADUCK, CONNECTION 'ora_bulk')`. O destino é o nome da tabela no Oracle, sem catálogo.

| Tag | Substitui |
| --- | --- |
| `{{tag_table_name}}` | nome da tabela no `dk` |
| `{{tag_column_expressions}}` | colunas, com `CAST` para os tipos que o oraduck não aceita (`UUID` e `TIMESTAMPTZ`) |
| `{{tag_table_load_name}}` | nome da `_LOAD` no Oracle, ex.: `BDQ.TST_CONTA_LOAD` |

**`duckdb_select_DI_LOAD_MAPPING.sql.template`**: lê `ora.BDQ.DI_LOAD_MAPPING` com `LIFECYCLE_STAGE = 'QUALIFIED'`. Sem tags.

**`oracle_*.sql.template`**

**`oracle_create_DI_LOAD_TABLES.sql.template`**: instalação, executada uma vez fora do pipeline: as três `DI_*` e o índice em `FILE_SHA256`. Sem tags.

**`oracle_create_TABLE.sql.template`**: cria a tabela final com o padrão da seção 7, quando ela ainda não existe.

| Tag | Substitui |
| --- | --- |
| `{{tag_table_name}}` | nome da tabela |
| `{{tag_columns}}` | definição das colunas, do cadastro |
| `{{tag_columns_pk}}` | `CONSTRAINT PK_... PRIMARY KEY (...)` |
| `{{tag_partition_clause}}` | cláusula de partição e subpartição; vazia se não houver `DATA_REFERENCIA` |

**`oracle_select_TABLE_METADATA.sql.template`**: dicionário: colunas, tipos, tamanhos, CHECKs, PK e partição.

| Tag | Substitui |
| --- | --- |
| `{{tag_table_name}}` | nome da tabela |

**`oracle_create_TABLE_LOAD.sql.template`**: `CREATE TABLE <TABELA>_LOAD AS SELECT <colunas> FROM <TABELA> WHERE 1 = 0`, sem índices.

| Tag | Substitui |
| --- | --- |
| `{{tag_table_name}}` | tabela final |
| `{{tag_table_load_name}}` | nome da `_LOAD` |
| `{{tag_column_names}}` | colunas não virtuais |

**`oracle_truncate_TABLE_LOAD.sql.template`**: esvazia a `_LOAD`.

| Tag | Substitui |
| --- | --- |
| `{{tag_table_load_name}}` | nome da `_LOAD` |

**`oracle_insert_TABLE_APPEND.sql.template`**: `INSERT /*+ APPEND */` da `_LOAD` para a tabela final.

| Tag | Substitui |
| --- | --- |
| `{{tag_table_name}}` | tabela final |
| `{{tag_table_load_name}}` | `_LOAD` |
| `{{tag_column_names}}` | colunas |

**`oracle_insert_TABLE_MERGE.sql.template`**: `INSERT /*+ APPEND */ … WHERE NOT EXISTS` pela PK.

| Tag | Substitui |
| --- | --- |
| `{{tag_table_name}}` | tabela final |
| `{{tag_table_load_name}}` | `_LOAD` |
| `{{tag_column_names}}` | colunas |
| `{{tag_primary_key_columns}}` | colunas da PK |

**`oracle_alter_TABLE_READ_WRITE.sql.template`** e **`oracle_alter_TABLE_READ_ONLY.sql.template`**: MERGE; abrem e fecham a tabela para escrita.

| Tag | Substitui |
| --- | --- |
| `{{tag_table_name}}` | tabela final |

**`oracle_alter_PARTITION_READ_ONLY.sql.template`**: bloco PL/SQL que renomeia a partição do mês (`RENAME PARTITION FOR (DATE …)`), só se ela ainda não tiver o nome final, e a deixa `READ ONLY`. Pode ser repetido sem erro.

| Tag | Substitui |
| --- | --- |
| `{{tag_table_name}}` | tabela |
| `{{tag_partition_name}}` | `P_<TABELA>_DATA_REFERENCIA_YYYYMM01` |
| `{{tag_data_reference_date}}` | ex.: `DATE '2026-09-01'` |

**`oracle_select_PARTITION_COUNT.sql.template`**: R4, `COUNT(*)` da partição do mês.

| Tag | Substitui |
| --- | --- |
| `{{tag_table_name}}` | tabela |
| `{{tag_data_reference_date}}` | data da partição |

**`oracle_gather_TABLE_STATS.sql.template`**: bloco PL/SQL de estatísticas da partição ou da tabela.

| Tag | Substitui |
| --- | --- |
| `{{tag_table_name}}` | tabela |
| `{{tag_partition_name}}` | partição; vazio para MERGE |

**`oracle_update_DI_LOAD_MANIFEST.sql.template`**: atualiza estado e contagens de um manifesto pelo ID.

| Tag | Substitui |
| --- | --- |
| `{{tag_manifest_id}}` | `ID_DI_LOAD_MANIFEST` |
| `{{tag_set_clause}}` | pares `COLUNA = valor` a atualizar |

## 9. Funções R

Uma função por arquivo, cabeçalho roxygen2 completo, sem `for`, sem função nomeada dentro de função.

**`gpc.gerais/Funcoes`: funções existentes** (testadas no servidor; o ingestion só as chama)

| Função | Faz | Devolve |
| --- | --- | --- |
| `DuckdbConnection()` | Devolve a conexão ativa com o DuckDB, com os catálogos `im`, `dk`, `ora` e `ora_bulk` | conexão |
| `DuckdbExecute(querySQL)` | `DBI::dbExecute(DuckdbConnection(), querySQL)` | nada |
| `DuckdbGetQuery(querySQL)` | `DBI::dbGetQuery(DuckdbConnection(), querySQL)` | data frame |
| `TemplateRead()` | Lê um template | texto do template |
| `TemplateRender()` | Lê o template pela `TemplateRead()` e troca as tags `{{tag_*}}` | SQL pronto |

**`gpc.gerais/Funcoes`: funções novas** (reutilizáveis)

| Função | Faz | Devolve |
| --- | --- | --- |
| `DuckdbOracleExecute(querySQL)` | Executa um comando ou bloco PL/SQL no Oracle por `oracle_execute('ora', …)`, com as aspas simples dobradas | linhas afetadas |
| `DuckdbOracleQuery(querySQL)` | Executa uma consulta nativa no Oracle por `oracle_query('ora', …)`, com as aspas simples dobradas | data frame |
| `DuckdbWriteTable()` | Grava um data frame em uma tabela qualificada (INSERT a partir do data frame registrado na `DuckdbConnection()`) | linhas gravadas |
| `FileSha256()` | SHA-256 de um arquivo | texto de 64 caracteres |
| `GenerateUUIDv7()` | UUIDv7 (RFC 9562) pelo `uuidv7()` do DuckDB | texto de 36 caracteres |
| `LogNodeRun()` | Envolve o comando de cada node (via `tar_hook_outer()`); no `on.exit()`, chama `log_stop()` | resultado do comando |
| `LogNodeRunTelemetry()` | `log_stop()` e `log_start()` do autometric no início do node, no arquivo `telemetry/` do store | invisível |

**`gpc.ingestion/Funcoes`** (exclusivas)

| Função | Faz | Devolve |
| --- | --- | --- |
| `IngestionFindLoadPeriod()` | Acha o mês completo mais antigo na entrada (`bdqv01` e `bdqv02` presentes) | data `YYYY-MM-01` |
| `IngestionCheckLoadPeriod()` | Para com aviso se o mês já tem execução `COMPLETE` | `TRUE` |
| `IngestionReadContracts()` | Lê e valida os YAML de `cadastro/` | lista de contratos |
| `IngestionSyncLoadMapping()` | Grava o contrato vigente em `DI_LOAD_MAPPING` (MERGE pela `TABLE_CODE`) | recibo |
| `IngestionInitializeRun()` | Cria a execução do mês em `DI_LOAD_RUN`; no reinício, devolve a mesma execução a `RUNNING` | `ID_DI_LOAD_RUN` |
| `IngestionCheckZipContents()` | Confere os ZIPs com as tabelas DBC do cadastro; código sem arquivo para com orientação | data frame dos pares TXT e layout |
| `IngestionReadTableMetadata()` | Cria a tabela final se faltar (`oracle_create_TABLE`, a partir do cadastro); junta layout e dicionário Oracle; monta as regras de validação | lista de metadados |
| `IngestionStageDbcFile()` | Hash, regra de reinício, salto ou falha, stage e fallback CP1252; manifesto `STAGED` | recibo |
| `IngestionValidateTableStage()` | Executa as regras e a PK; grava auditoria e contagens | recibo |
| `IngestionLoadTableMirror()` | Espelho em `dk.main`; manifesto `DUCKDB_LOADED` | recibo |
| `IngestionLoadTableOracle()` | `_LOAD` (cria se faltar e esvazia), `COPY` oraduck, insert, partição ou read only, estatísticas; manifesto `ORACLE_LOADED`. Com o manifesto já em `ORACLE_LOADED`, só devolve o recibo. APPEND com a partição do mês já carregada pula só o `COPY` e o insert, e refaz os passos seguintes | recibo |
| `IngestionReconcileTableLoad()` | Confere R1 a R4; diferença vira `FAILED` | recibo |
| `IngestionFinalizeRun()` | Fecha a execução (`COMPLETE` ou `FAIL`) | recibo |
| `IngestionArchiveZipFiles()` | Move os ZIPs para o backup do mês | caminhos novos |

**Appendix:** uma função por fonte, com nome `IngestionAppendix<Fonte>()`, na mesma pasta. Cada uma lê o arquivo, grava o stage (`duckdb_create_TABLE_STAGE_FROM_FILE`, ou, para YAML, converte o conteúdo em data frame e grava pela `DuckdbWriteTable()`) e registra o manifesto `STAGED` com o hash. Daí em diante, validação, espelho e carga Oracle são os mesmos das tabelas DBC. A função absorve as mudanças da fonte: ajusta nomes de colunas, tipos e ordem, e remove coluna nova sem valor.

## 10. Pipeline `targets`, reinício e telemetria

`_Main.R` acha o mês, confere se ele já tem execução `COMPLETE`, aponta o store para `/soft/bdq/data/ufrgs/gpc.ingestion/YYYYMM` e chama `targets::tar_make()`. Em caso de erro, fecha a execução como `FAIL`.

`_targets.R`:

- Lê os contratos (`IngestionReadContracts()`).
- **DBC:** `tar_map()` com uma raia por tabela DBC.
- **Appendix:** descobre as funções com `ls(pattern = "^IngestionAppendix")` e cria um `tar_target()` por função. Não há lista manual.

```mermaid
flowchart TD
  A[_Main.R<br/>FindLoadPeriod + CheckLoadPeriod] --> B[contracts<br/>ReadContracts]
  B --> M[mapping<br/>SyncLoadMapping]
  M --> R[run<br/>InitializeRun]
  R --> C[zips<br/>CheckZipContents, so DBC]
  C --> D1[metadata_TABELA]
  D1 --> D2[stage_TABELA<br/>StageDbcFile ou IngestionAppendix*]
  D2 --> D3[validate_TABELA]
  D3 --> D4[mirror_TABELA]
  D4 --> E{duckdb_done<br/>todas as tabelas}
  E --> F1[oracle_TABELA<br/>LoadTableOracle]
  F1 --> F2[reconcile_TABELA]
  F2 --> G{oracle_done}
  G --> J[finalize<br/>FinalizeRun]
  J --> K[archive<br/>ArchiveZipFiles]
```

As caixas `_TABELA` se repetem por tabela. `duckdb_done` e `oracle_done` são `tar_combine()`: o Oracle só começa quando todas as tabelas, DBC e appendix, passaram pelo DuckDB. O fluxo detalhado está em `docs/fluxo_ingestion.mmd`.

**Reinício:** basta rodar `_Main.R` de novo.

- O store do mês guarda os nodes concluídos, e o `targets` os pula.
- A execução do mês é a mesma: o `ID_DI_LOAD_RUN` fica no store.
- Os nodes refeitos consultam o manifesto antes de gravar. O passo já feito só devolve o recibo.
- Cada passo no Oracle pode ser repetido: a `_LOAD` é esvaziada antes do `COPY`; o MERGE só insere chaves ausentes; o APPEND confere a partição do mês antes de inserir e, se ela já estiver carregada, segue para os passos seguintes; a partição só é renomeada se ainda não tiver o nome final.

**Telemetria:** o `tar_hook_outer()` envolve o comando de cada node em `LogNodeRun()`. Nenhuma função do pipeline chama o `autometric` diretamente.

- `LogNodeRunTelemetry()` chama `autometric::log_stop()` e depois `autometric::log_start()` antes do comando do node. O arquivo é `telemetry/<node>_<AAAAMMDD_HHMMSS>.log` dentro do store.
- Um arquivo por node. O processo monitorado é `Sys.getpid()`: o worker do crew ou a sessão principal, nos nodes com `deployment = "main"`.
- O nome do node entra em `pids` como vetor nomeado, para que cada linha identifique a origem.
- O `on.exit()` de `LogNodeRun()` chama `autometric::log_stop()`, para que a gravação ocorra mesmo se o node falhar.
- Intervalo de leitura de 1 segundo.
- Nome do node sem `|`, que é separador do log.
- O pacote `autometric` é obrigatório. Se não estiver instalado, a execução para com erro, para não rodar sem registro.
- Node com menos de 1 segundo não gera linhas. Isso é comportamento esperado.

## 11. Adicionar uma tabela

**Appendix (fonte nova):**

1. Colocar o arquivo em `appendix/`, com o nome `<origem>_<assunto>_<especifico>.<ext>`.
2. Criar `cadastro/<table_code>.yaml` com o cadastro da seção 5.
3. Criar `IngestionAppendix<Fonte>()` em `Funcoes/`, com a leitura específica da fonte.
4. Executar. O `targets` descobre a função sozinho com `ls()`, e a tabela final é criada se ainda não existir.

**DBC (tabela nova no ZIP):**

1. Criar `cadastro/<table_code>.yaml` com `origin: DBC`.
2. Garantir que o TXT e o layout estão no ZIP.
3. Executar. A raia é criada pelo `tar_map()`, e a tabela final é criada se ainda não existir.

## 12. Comportamento das extensões Oracle

Confirmado no código-fonte da [extensão oracle](https://github.com/cofin/duckdb-oracle) e do [oraduck](https://github.com/hugues31/oraduck).

**Extensão `oracle` (`ora`)**

- `oracle_execute('ora', '<comando>')` roda um comando ou um bloco PL/SQL no Oracle. Recusa `SELECT`. Faz commit a cada chamada. Depois de DDL, limpa o cache do catálogo `ora`.
- `oracle_query('ora', '<consulta>')` roda um `SELECT` nativo e devolve o resultado ao DuckDB.
- O comando vai como texto entre aspas simples: as aspas simples de dentro são dobradas.
- Gravação em `ora.BDQ.*` pelo catálogo (`INSERT`, `UPDATE`) é atômica por comando e não roda dentro de transação explícita do DuckDB.

**`oraduck` (`ora_bulk`)**

- `COPY (SELECT …) TO '<SCHEMA>.<TABELA>' (FORMAT ORADUCK, CONNECTION 'ora_bulk')` carrega em direct path. O número de sessões Oracle segue o `threads` do DuckDB.
- A tabela de destino precisa existir. Tabela com índice é recusada; por isso a `_LOAD` não tem índice.
- Uma linha inválida derruba o `COPY` inteiro: não há arquivo de rejeitos. A validação no DuckDB vem antes.
- Nada fica visível antes do fim do `COPY`.
- Texto vazio vira `NULL`. Tipos aceitos: inteiros, `DECIMAL`, `DOUBLE`, `VARCHAR`, `DATE` e `TIMESTAMP`. `UUID` e `TIMESTAMPTZ` precisam de `CAST`.

## 13. Pendência

O template `oracle_create_TABLE` só é usado quando a tabela final ainda não existe. `ROW ARCHIVAL`, `CLUSTERING` e `ANNOTATIONS` diferem entre os DDL de referência (`CONTA_BANRISUL` e `CADASTRO_SUBCANAL`). Confirmar quais cláusulas entram antes de gerar o template.
