# Pendências do gpc.ingestion

## Em andamento

- Log em JSON Lines com o logger em todos os passos do pipeline, gravado em `<store>/logger/pipeline.log` e exibido no painel de processamento.

## Próximas

- Telemetria com o autometric: medir também os processos do Quack, do Valkey e do Oracle, marcar o passo com `log_phase_set`, consolidar por passo e exibir no painel.
- IngestBackup: implementar a carga a partir do backup (histórico completo ou recarga de um mês) pelo mesmo RunPipeline da IngestCurrent.
- Painel de processamento, relatório e painel HTML: migrar a leitura das tabelas DI_LOAD_* para DI_INGEST_* e DQ_PROFILE_COLUMN e voltar a chamá-los na IngestCurrent.
- Cabeçalhos roxygen2 das funções, quando solicitados.
- Documentação (docs/, README, AGENTS.md, plano_producao.md) desatualizada, a atualizar quando solicitada.
- Taxonomia do processo, em discussão: Program (`_Main.R` / IngestCurrent) > Process (Initiation, Execution = RunPipeline por tabela, Closure) > Phase > Stage > Operation > Block > Instruction. O flow não lê comentários dentro do `tar_plan`, então o diagrama do pipeline fica com `tar_mermaid`/`tar_visnetwork` e o flow vai no roxygen de cada função.
- Automatizar a decisão do driver do Db para leitura entre ROracle, DuckDB com oracle ou oraduck.
