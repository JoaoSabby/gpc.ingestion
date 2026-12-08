# gpc.ingestion

Importação mensal das tabelas contidas nos dois ZIPs do mês (`bdqv01` e `bdqv02`) para o Oracle, schema `BDQ`, com stage, padronização e validação no DuckDB. Cada tabela passa por doze passos registrados; um erro em uma tabela não para as outras, e a reexecução continua do passo em que parou.

O [plano de produção](plano_producao.md) é a referência de arquitetura, nomes e regras. O [fluxograma](docs/fluxo_ingestion.png) mostra o processo, e o [checklist](docs/checklist_implementacao.md) liga cada passo aos seus scripts. O [Tech Guide](docs/_tech_guide/index.html) reúne toda a documentação do processo, em HTML e em PDF; para gerá-lo, execute `source("build.R")` na pasta `docs/`.

## Estrutura

```text
gpc.ingestion/
├── _Main.R                 # ponto de entrada da importacao mensal
├── _targets.R              # pipeline targets
├── Funcoes/                # funcoes do ingestion (Ingestion*)
├── gpc.gerais/Funcoes/     # funcoes gerais novas (destino: gpc.gerais)
├── gpc.templates/          # templates SQL (destino: R_DIR_TEMPLATE)
├── instalacao/             # DDL das tabelas DI_*
├── docs/                   # Tech Guide (Quarto), fluxograma e checklist
└── testes/                 # scripts de verificacao do ambiente
```

## Antes da primeira execução

1. Criar as tabelas de controle com `instalacao/oracle_create_DI_LOAD_TABLES.sql`.
2. Cadastrar as tabelas do processo em `BDQ.DI_LOAD_MAPPING` (`TABLE_CODE`, `TABLE_NAME`, `BATCH_NUM`, `LOAD_MODE`).
3. Disponibilizar os templates de `gpc.templates/` em `R_DIR_TEMPLATE`.

## Execução

A partir da pasta do projeto:

```bash
Rscript _Main.R
```

O script decide o mês, executa o pipeline e informa a situação de cada tabela. Com alguma tabela em `FAIL`, a execução fica em aberto: depois de corrigir a causa, basta rodar o mesmo comando de novo.
