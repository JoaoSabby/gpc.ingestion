# Backlog do gpc.ingestion

Itens para depois do refactory das tabelas DI e DQ (18/12). O `AGENTS.md` e o código da
`main` prevalecem sobre este arquivo.

## Pipeline

- Perfil periódico das tabelas MERGE: no MERGE a `PublishProfile` não grava.
- `Db()` aceitar `Id()` no `tableName` e repassar ao `tbl()`, inclusive no `docker/gerais/Db.R`.
  Hoje a leitura do dicionário vai por templates passthrough nas visões `USER_*`.
- Consulta de medidas da `PublishProfile`: o Oracle aceita até 1000 itens no `SELECT`
  (cerca de 70 colunas contínuas); dividir a consulta se aparecer tabela maior.
- Cercas de Tukey passadas ao Oracle como literal com 15 dígitos; ler os quartis no próprio
  Oracle se a precisão importar.
- Deriva de estrutura entre meses (layout e dicionário) e alerta no relatório.
- `EnrichTable_<TABELA>`: o nó está comentado na fase Validation até a primeira tabela que
  precise.
- `IngestBackup`: carga a partir do backup pelo mesmo `RunPipeline`.

## Monitor, relatório e painel

- Painel global de todas as tabelas e meses (removido no refactory; o resultado por tabela
  está no Ingestion Report).
- Voilà: conferir os nomes das fases novas (Setup, Acquisition, Contract, Staging,
  Validation, Publication, Teardown).
- Ingestion Report quando o pipeline falha antes do Teardown ou no MERGE de arquivo igual.
- Telemetria com o autometric: medir também os processos do Quack, do Valkey e do Oracle.

## Documentação

- README e `plano_producao.md` desatualizados; atualizar quando solicitado.
- Taxonomia do processo: Program > Process > Phase > Stage > Operation > Block > Instruction.
- Automatizar a escolha do driver do `Db` para leitura entre ROracle, DuckDB com `oracle` ou
  `oraduck`.

## Conferir no ludu

- Scripts de teste do Docker (`docker/teste/executar_teste.R` e `executar_cenarios.R`) ainda
  leem o manifesto antigo (`ID_DI_INGEST_MANIFEST_ORIGINAL`); migrar antes do próximo teste.

- `USER_ANNOTATIONS_USAGE` no 19.32 e as annotations `HASH`, `ID` e `PROFILE`.
- `json_schema_is_valid` do DuckDB com o contrato lido por `read_text` no servidor do Quack.
- Inserção de `BLOB` JSON pelo catálogo `ora` (`encode`) na `DI_INGEST_AUDIT` e na
  `DQ_PROFILE_COLUMN`.
