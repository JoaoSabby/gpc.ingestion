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
├── docker/                 # ambiente de teste integrado (Oracle, R, DuckDB e quack)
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

## Teste integrado em contêiner

O `docker/compose.yaml` sobe um Oracle de teste e um contêiner com R 4.6.1, DuckDB 2.0.1, as extensões, o Instant Client 19.32 e os servidores quack dos catálogos `im` e `dk`. A partir da pasta `docker/`:

```bash
docker compose up -d --build
docker compose exec ludu Rscript docker/teste/preparar_teste.R
docker compose exec ludu Rscript _Main.R
```

Para testar no Oracle Database 19c Enterprise Edition, com a imagem oficial do Oracle Container Registry (exige `docker login container-registry.oracle.com`, aceitar os termos do repositório `database/enterprise_ru` e uma Release Update 19.28 ou posterior, por causa das `ANNOTATIONS`), acrescenta-se `-f compose.yaml -f compose.oracle19.yaml` a cada comando `docker compose`.

O primeiro `_Main.R` carrega setembro de 2026; o segundo, outubro. O `preparar_teste.R` recomeça o teste do zero: recria as tabelas no Oracle, esvazia a entrada, o backup e os stores e grava os ZIPs. Os scripts de `testes/` rodam no mesmo contêiner (`docker compose exec ludu Rscript testes/01_oracle_blob.R`). As funções de `docker/gerais/` substituem as de `gpc.gerais` só nesse ambiente.

