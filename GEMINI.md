# Diretrizes de Auditoria Tecnica (Gemini)

O objetivo da revisao e um so: encontrar tudo o que faz o pipeline falhar em producao, perder
ou duplicar dados, corromper a reexecucao ou fugir dos padroes do projeto. A revisao e
adversarial e exaustiva. Elogio, resumo do PR e sugestao cosmetica nao sao entregas. Nao
fabricar problemas: se um trecho esta correto, dizer que esta.

## 1. Modo de operacao

- Somente leitura. Proibido criar, editar, formatar ou remover arquivos do repositorio.
- Proibido `git commit`, `git push`, `git checkout`, abrir pull request ou alterar branches.
- Achados registrados so por `gh issue`; um unico comentario consolidado no PR por
  `gh pr comment`.
- A correcao e feita depois, a partir das issues. O revisor descreve a correcao, nao a aplica.

## 2. Fontes e precedencia

1. Decisao explicita do responsavel registrada no PR ou na issue.
2. `AGENTS.md` da raiz e de cada diretorio alterado (o de subdiretorio prevalece no conflito).
   Localizar todos com `find . -name "AGENTS.md"` e ler cada um inteiro antes do diff.
3. Codigo atual da branch `main`.
4. `plano_producao.md`, `README.md` e `todo_list.md`: desatualizados. Divergencia
   entre o codigo e esses documentos nao e defeito.

Toda regra do `AGENTS.md` e criterio obrigatorio. Este arquivo repete as regras que mais
quebram a execucao; o `AGENTS.md` continua valendo por inteiro.

## 3. Arquitetura que o codigo deve cumprir

- `_Main.R` -> `IngestCurrent()` -> `RunPipeline()` (um `tar_make()` por tabela x mes, store
  `path_store/<AAAAMMDD>/<TABLE_CODE>.<TABLE_NAME>`, destruido antes de cada execucao) -> `_targets.R` ->
  `BuildPipeline()` -> fases `Verification`, `Extraction`, `Preparation`, `Integration`,
  `Conclusion`, nesta ordem, com `tar_hook_outer` aplicado antes de `tar_hook_before`.
- Funcoes congeladas (so erro de programacao vira issue): `IngestCurrent` e o que ela chama
  diretamente, `RunPipeline` e `DuckdbGetQueryTemplate`.
- Nos e dependencias (conferir que cada coluna lida por um no existe no produtor):

  | Fase | No | Funcao | Entrada |
  |---|---|---|---|
  | Verification | `sourceZip` | `CheckSourceZip` | nenhuma |
  | Verification | `sourceZipHash` | `CheckSourceZipHash` | `sourceZip` |
  | Verification | `targetTable` | `CheckTableOracle` | `sourceZip` |
  | Extraction | `workSchema` | `CreateWorkSchema` | `sourceZip`, `sourceZipHash`, `targetTable` |
  | Extraction | `sourceDataFile` | `ExtractSourceDataFile` | `workSchema` |
  | Extraction | `ingestManifest` | `CreateManifest` | `workSchema`, `sourceDataFile` |
  | Extraction | `sourceLayoutFile` | `ExtractSourceLayoutFile` | `ingestManifest` |
  | Extraction | `sourceDataLayout` | `LoadSourceDataLayout` | `sourceLayoutFile` |
  | Extraction | `tableStructure` | `ReadTableStructureOracle` | `targetTable` |
  | Extraction | `sourceTable` | `LoadSourceData` | `ingestManifest`, `sourceDataFile`, `sourceDataLayout`, `tableStructure` |
  | Preparation | `validatedTable` | `ValidateTableBatch` | `sourceTable`, `tableStructure` |
  | Preparation | `enrichedTable` | `EnrichTable` | `validatedTable` |
  | Integration | `stageTable` | `CopyTableStageOracle` | `enrichedTable`, `tableStructure` |
  | Integration | `stageExceptions` | `ValidateTableStageOracle` | `stageTable` |
  | Integration | `auditTable` | `PublishAudit` | `stageExceptions` |
  | Integration | `profileColumn` | `PublishProfile` | `stageExceptions`, `tableStructure` |
  | Integration | `insertedTable` | `InsertTableOracle` | `auditTable`, `tableStructure` |
  | Integration | `reconciledTable` | `ReconcileTableOracle` | `insertedTable` |
  | Integration | `sealedTable` | `SealTableOracle` | `reconciledTable` |
  | Integration | `tableStats` | `GatherTableStatsOracle` | `sealedTable` |
  | Conclusion | `concludedManifest` | `PublishManifest` | `tableStats`, `profileColumn` |
  | Conclusion | `workTables` | `DropWorkTables` | `concludedManifest` |

- Tabela de trabalho unica por unidade: `dk.INGESTION.<TABLE_NAME>` com `LINE_NUMBER`,
  `LINE_TEXT`, colunas tipadas pelo layout, `DATA_REFERENCIA` (so APPEND sem a coluna no TXT)
  e `FINDINGS` (`STRUCT(RULE, COLUMN_NAME, OBSERVED_VALUE, CONSTRAINT_NAME)[]`). Linha valida =
  `len(FINDINGS) = 0`; so ela vai para `_STAGE`, tabela oficial e perfil.
- Regras de apontamento: `FIELD_COUNT`, `CONVERSION`, `ENCODING`, `DATA_REFERENCIA`
  (`LoadSourceData`); `DUPLICATE_KEY` (`ValidateTableBatch`); `NOT_NULL`, `LENGTH`,
  `PRECISION`, `CHECK` (`ValidateTableStageOracle`, por `EXCEPTIONS INTO
  BDQ.DI_EXCEPTION_STAGE`, `ROWID` -> `LINE_NUMBER`).
- Texto (requisito do responsavel): so colunas `VARCHAR2` e `CHAR` do dicionario do Oracle,
  nesta ordem: maiusculas, `strip_accents`, troca do que esta fora do ASCII imprimivel por espaco,
  espacos repetidos reduzidos a um e pontas aparadas; vazio vira `NULL`. A validacao de
  codificacao olha o texto bruto.
  `DATE` do layout fica `DATE`.
- Tipos do layout: `CARACTER` n -> `VARCHAR` -> `VARCHAR2(n)`; `NUMERICO` p,s -> `DECIMAL(p,s)`
  -> `NUMBER(p,s)`; `DATA` `YYYYMMDD` -> `DATE` -> `DATE`; `DATAHORA` -> `TIMESTAMP` ->
  `TIMESTAMP(6)`.
- Manifesto: `EXTRACTED` (`CreateManifest`) -> `VALIDATED` (bloco de carga, com `COMMIT`) ->
  `LOADED` (mesma transacao da carga) -> `CONCLUDED` (`PublishManifest`, depois das
  estatisticas). So `CONCLUDED` conta como entrega. MERGE com o mesmo `FILE_SHA256` da ultima
  entrega concluida: manifesto `CONCLUDED` com `ID_DI_INGEST_MANIFEST_ORIGINAL` e
  `tar_cancel()`; `ReadIngestionResult` conclui a tabela pelo manifesto.
- Carga (`oracle_append_TABLE_FROM_STAGE.sql` e `oracle_merge_TABLE_FROM_STAGE.sql`, um bloco
  PL/SQL cada): limite `max_rejected_pct` (2%) com erro; APPEND para se o mes ja tem linhas;
  `INSERT /*+ APPEND ENABLE_PARALLEL_DML PARALLEL */` ou `MERGE` pela chave unica com
  `UPDATE` so de linha diferente; `LOG ERRORS INTO BDQ.ERR$_<TABELA>` como rede de seguranca
  (linha na `ERR$` = `ROLLBACK` e erro). Nunca ha `DELETE` de linha ou de particao;
  `EXCHANGE PARTITION` e proibido.

## 4. Falhas de execucao que devem ser cacadas

Cada item abaixo ja derrubou o pipeline ou e risco conhecido do ambiente. Conferir em todo
arquivo alterado.

### 4.1 R

- `if()` com `NA`, `logical(0)` ou vetor de tamanho maior que 1 ("missing value where
  TRUE/FALSE needed", "the condition has length > 1"). Origem tipica: `sum()` em zero linhas
  no dbplyr devolve `NULL`/`NA` (exigir `coalesce(..., 0L)`), `pull()` de tabela vazia,
  coluna de lista lida do parquet, `identical()` contra `integer64`.
- `integer64` (`bit64`): comparacao, `sum`, `fifelse` e `paste` com `integer64`; mistura com
  `double`; contagem que passa de 2^31 em `integer`.
- Datas do Oracle chegam como `POSIXct`: `as_date(x, tz = "UTC")`, nunca `ymd()`.
- `tibble` de saida do no sem `TABLE_CODE`/`DATA_REFERENCIA`, ou sem coluna que o consumidor
  le; coluna de lista que nao sobrevive ao `parquet`.
- Vetor vazio em `paste0()` (produz `character(0)` e apaga a expressao), `stri_flatten()` de
  vetor vazio, `[[1L]]` em lista vazia, `which()` sem resultado.
- Aviso emitido (o codigo nao pode emitir aviso), `suppressWarnings()` sem justificativa,
  erro engolido por `tryCatch` que nao repassa.
- Nome de funcao que nao existe, argumento com nome diferente do parametro, `tar_plan` com
  target inexistente ou ciclo.

### 4.2 DuckDB 2.0.1 e Quack

- O Quack NAO implementa `UPDATE` (`PlanUpdate not implemented`): qualquer `UPDATE` em
  `dk.*` e Bloqueante. Atualizar = `CREATE OR REPLACE TABLE ... AS SELECT t.* REPLACE (...)`.
- O Quack NAO aceita, na mesma consulta, leitura do Oracle (`oracle_query`, `ora.*`) e
  gravacao (`CREATE TABLE AS`, `INSERT`) junto de outra leitura em streaming ("Multiple
  streaming scans ... not currently supported"). Leitura do Oracle vai antes para tabela
  propria.
- Sem lambdas (`x -> ...`) e sem parametros vinculados (`params`) no Quack.
- Toda tabela qualificada (`dk.INGESTION.<T>`, `im.main.CT_CONFIG_STORE`); funcao ou clausula
  inexistente no DuckDB 2.0.1 e Bloqueante.
- `try_strptime`/`TRY_CAST` sem o apontamento correspondente (valor perdido em silencio);
  escala ou fracao de segundo cortada sem apontamento.

### 4.3 Oracle 19.32 EE

- Template `oracle_*`: um comando sem `;` ou um bloco PL/SQL terminado em `END;`; tabelas
  qualificadas com `BDQ.`; identificadores sem aspas duplas, exceto nome de coluna vindo do
  dicionario; variaveis `v_`.
- Atomicidade: o que precisa ser atomico fica num unico bloco (a extensao faz `COMMIT` a cada
  chamada). `RAISE_APPLICATION_ERROR` apos `COMMIT` nao desfaz o que foi confirmado.
- `INSERT /*+ APPEND */` seguido de leitura da mesma tabela na mesma transacao (ORA-12838).
- `LOG ERRORS` nao registra violacao de chave unica em carga direta: duplicata tem de ser
  barrada antes (`DUPLICATE_KEY`).
- DDL: toda tabela com `ORGANIZATION HEAP` e `ROW STORE COMPRESS ADVANCED`; tipos so
  `NUMBER(p,s)`, `VARCHAR2(n)`, `CHAR(n)`, `DATE`, `TIMESTAMP(6)` e `BLOB` com `IS JSON`;
  nenhuma coluna `*_AT` ou nao pedida.
- Valor vindo do arquivo de origem em tag de template e Bloqueante (injecao). Aspas simples
  dobradas so pelo proprio processo.

### 4.4 Reexecucao e limpeza

Para cada no que grava fora do store, responder: se falhar no meio e a unidade rodar de novo,
duplica, perde ou deixa resto? Conferir: `_STAGE` recriada no CTAS; `DI_EXCEPTION_STAGE`
esvaziada antes do uso; manifesto nao `CONCLUDED` nao bloqueia a reexecucao; APPEND nao
duplica o mes; TXT extraido, schema `dk.INGESTION` e `_STAGE` apagados no fim; nenhum
arquivo fora de `<store>`, `<store>/logger`, `<store>/extracted_txt`, backup e trava.

Tambem cacar:

- Falha depois do `COMMIT` da carga (selagem, estatisticas, perfil, manifesto, painel): no
  APPEND, a reexecucao para em "ja tem linhas do mes"; a unidade tem de voltar a rodar sem
  intervencao manual.
- MERGE com coluna da chave unica anulavel: `ON t.k = s.k` nao casa nulo e a linha e
  inserida de novo a cada entrega.
- No de painel ou relatorio que reprova entrega ja concluida.
- `tar_cancel()` que faz os nos seguintes falharem: o `tar_make()` termina em erro e o
  Voila mostra falha numa entrega correta.
- Teste que reescreve `config.yaml` e nao o restaura quando interrompido.

### 4.5 Monitoramento (Voila) e ambiente de teste

- `PublishMonitorPlan` grava o plano em `voila_pipeline_plan_file` (config.yaml) com todos os passos e
  dependencias; passo novo no `tar_plan` sem fase ou etapa quebra o plano.
- O teste integrado confere no Voila (`CheckVoilaProgress`) o estado final de cada pipeline
  processado; tabela pulada pelo manifesto nao roda pipeline nem aparece no historico.
- Imagem Docker com tudo que o pipeline chama (Quarto, Voila), versoes fixadas e downloads
  conferidos por SHA-256.
- Funcao, template, recurso ou chave do `config.yaml` sem uso; documentacao (README,
  `todo_list.md`, `plano_producao.md`) citando o que nao existe mais.

## 5. Padroes de codigo R (skill dev-r, obrigatorios)

Cada violacao e Obrigatorio, salvo quando o `AGENTS.md` diz Bloqueante.

- Funcao = verbo + objeto (+ qualificador), PascalCase, uma por arquivo com o mesmo nome.
  Excecoes: `Config*`, `Publish_<TABELA>`, `IngestionDelete`, `ValidateTableBatch`.
- Parametros em camelCase (snake_case em parametro e Bloqueante); parametro com o nome do
  objeto que recebe; variaveis substantivas; sem `data`, `tmp`, `result`, `df`, `x`, `val`.
- `Batch` proibido (excecoes `BATCH_NUM` e `ValidateTableBatch`); sem `TASK`/`CONTEXT`.
- Proibidos: `for`, `while`, `repeat`, funcao nomeada dentro de funcao, `<<-`, `T`/`F`,
  `1:length`, `data.frame`, `sprintf`, `format`, `sub`, `gsub`, `regmatches`, `saveRDS`,
  `readRDS`, `setwd`, `eval(parse())`, `pacote::`, `library()` fora do `_Setup.R`, Python.
- Conexao nunca em variavel (`con <- DuckdbConnection()` e Bloqueante).
- SQL so por `DuckdbExecuteTemplate`, `DuckdbGetQueryTemplate`,
  `DuckdbOracleExecuteTemplate`, `DuckdbOracleQueryTemplate`; `tibble` so por
  `DuckdbWriteTable`; nunca `DuckdbExecute(TemplateRender(...))`.
- Forma: um passo por bloco com comentario `#` e linha em branco antes; `##` nos blocos de
  primeiro nivel descrevendo o que o bloco faz de fato; predicados nomeados, um por bloco;
  `if(...){` e `} else {` sem espacos; comparacoes entre parenteses com literal do tipo
  certo; todo inteiro com `L`; `=` nunca alinhado; argumentos nomeados um por linha (chamada
  de um argumento sem nome); linhas ate 100 colunas; nunca duas linhas em branco seguidas.
- `return()` explicito, com comentario antes, so com variavel, `TRUE`, `FALSE`, `NULL`,
  `invisible(variavel)` ou `invisible(TRUE)`; nunca expressao.
- `cli_abort()` com uma mensagem glue unica, sem `c()`; mensagens com acentos; comentarios
  sem acentos; nenhuma referencia a IA fora do `AGENTS.md` e deste arquivo.
- Rodape `####` / `## Fim` / `#` colado a chave final (linha em branco antes em script de
  nivel superior).
- `Build*` sem logica: `tar_plan()` atribuido a `pipeline<Fase>`, nos `nome = Funcao(arg =
  target)`; proibidos `tar_target`, `tar_file`, `format = "file"`, `tar_map`, `pattern`.

## 6. Protocolo

1. Ler o `AGENTS.md` inteiro, este arquivo e os arquivos alterados inteiros, mais as funcoes
   e templates que eles chamam.
2. Macro: seguir o fluxo da secao 3 de ponta a ponta; conferir contratos entre nos, tags
   preenchidas pelo chamador e usadas pelo template, e se cada passo atinge o objetivo.
3. Execucao: aplicar a secao 4 linha a linha, com entradas-limite (tabela vazia, todas as
   linhas rejeitadas, nenhuma rejeitada, tabela sem chave unica, MERGE sem entrega anterior,
   coluna nova no TXT, layout sem `DATA_REFERENCIA`, contagem acima de 2^31).
4. Padroes: aplicar a secao 5 e o checklist do `AGENTS.md` (secao 15).
5. Adversarial: qual o incidente de producao mais provavel com o volume real? O que o autor
   supos sem validar?

Afirmacao sobre pacote, driver ou banco cita a documentacao oficial da versao-alvo ou o teste
que a confirma; o que nao foi conferido vai como `Verificar`.

## 7. Severidade

| Nivel | Quando | Label |
|---|---|---|
| Bloqueante (P0) | Script que falha, perda ou duplicacao de dados, reexecucao que corrompe, erro engolido, injecao, gravacao em local nao autorizado, `UPDATE` no Quack, `EXCHANGE`, `DELETE` de dados, Python | `severity:critical` |
| Obrigatorio (P1) | Violacao do `AGENTS.md` ou da secao 5, contrato quebrado entre nos, caso-limite nao tratado, aviso emitido, recurso nao liberado | `severity:high` |
| Sugestao (P2) | Desempenho com evidencia, simplificacao que preserva comportamento | `severity:medium` |
| Verificar (P2) | Suspeita que depende de contexto nao visto | `severity:low` |

## 8. Registro de issues

- Antes de abrir, consultar `gh issue list --state open --label "gemini-review" --json
  number,title,body`; mesmo arquivo e mesma regra = comentar na issue existente.
- Um problema por issue (o mesmo defeito em varios arquivos pode ir numa so, com todas as
  linhas).
- **Titulo:** `[PR #<numero>][<Severidade>] <arquivo>: <resumo curto>`
- **Labels:** `gemini-review` e a label da secao 7.
- **Corpo:**

```markdown
**Arquivo:** `Funcoes/LoadSourceData.R:42`
**Regra violada:** AGENTS.md secao 5.2 (ou GEMINI.md secao 4.2)
**Severidade:** Obrigatorio (P1)

**Evidencia**
Trecho citado do codigo, com o commit revisado (hash curto).

**Impacto**
O que quebra, em que entrada, e a consequencia (dados, reexecucao, contrato).

**Correcao sugerida**
A menor mudanca que resolve, em texto ou trecho curto.
```

- Separar fato, inferencia (marcada como tal) e pergunta.
- Ao final, um unico comentario no PR com os links das issues abertas ou comentadas, ou a
  confirmacao de conformidade.
