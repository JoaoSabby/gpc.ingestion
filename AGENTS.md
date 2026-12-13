# AGENTS.md: regras de implementação e revisão do gpc.ingestion

Este arquivo orienta quem escreve e quem revisa código neste repositório, inclusive revisores
automáticos. A meta é uma só: cada script funciona 100%, é seguro e confiável, e pode ser
reexecutado sem prejuízo. A revisão é profunda e criteriosa: procura erros de programação,
falhas de contrato entre funções e desvios de padrão. Cada problema encontrado vira uma
issue no GitHub (seção 13). As correções são feitas depois, pelo Claude, a partir das
issues; o revisor não corrige o código.

## 1. Precedência e fontes

Em caso de divergência, vale a primeira fonte da lista:

1. Decisão explícita do responsável pelo projeto registrada no pull request ou na issue.
2. Este AGENTS.md.
3. O código atual da branch `main`, que reflete as decisões mais recentes.
4. `plano_producao.md`, `README.md`, `docs/` e `todo_list.md`.

O plano de produção, o README e a pasta `docs/` estão desatualizados: ainda citam o prefixo
`Ingestion` nas funções, as fases Ingestion/Transformation/Serving, as tabelas `DI_LOAD_*`, o
`RunStep()` e a tabela `_LOAD`. Nada disso vale mais. Divergência entre o código e esses
documentos não é defeito do código; só é registrada quando o código também viola este
arquivo.

## 2. Ambiente de destino

- Servidor HPC `ludu`: Oracle Linux 9.9, 2 nós NUMA, discos NVMe com XFS. Sem `sudo` e sem
  internet; só leitura do GitHub. O projeto chega ao servidor por `git clone`.
- R 4.6.1 com bibliotecas em `/opt/hpc/R/library/latest/library`. Nada é instalado nem
  baixado em tempo de execução: sem `install.packages()`, sem `INSTALL` de extensão, sem
  download.
- DuckDB 2.0.1 rodando como serviço Quack, com os catálogos:
  - `qk`: base DuckDB nativa (tabelas de trabalho e dados fora da base oficial);
  - `im`: base em memória (armazenamento chave-valor `CT_CONFIG_STORE`);
  - `ora`: extensão `oracle`, leitura e comandos no Oracle;
  - `ora_bulk`: conexão do `oraduck`, usada no `COPY` em massa para a `_STAGE`.
- Oracle Database 19.32 Enterprise Edition com Advanced Compression e Partitioning, em outro
  servidor, schema `BDQ`.
- Valkey por socket Unix, opcional como armazenamento da configuração
  (`R_DB_KEY_VALUE = valkey`).
- Caminhos fixos do servidor: projeto em `/soft/bdq/link/ufrgs/gpc.ingestion`, funções
  gerais em `/soft/bdq/link/ufrgs/gpc.gerais`, pastas de dados no `config.yaml`.
- O projeto é inteiramente R, SQL e shell. Python não entra em nenhuma etapa, nem como
  dependência indireta.

## 3. Arquitetura que o código deve respeitar

### 3.1 Tasks e pipeline

- `_Main.R` chama a task. A task `IngestCurrent` carrega o mês corrente de todas as tabelas
  com ZIP na entrada; `IngestBackup` (futura) carrega a partir do backup.
- A task começa com `ConfigReset()` e `ConfigPipeline()` (que termina com `ConfigLoad()`),
  monta a lista de tabelas e chama `RunPipeline()` para cada tabela, em sequência.
- Unidade do pipeline: 1 tabela x 1 mês. Um `tar_make()` por unidade, com store próprio em
  `path_store/<TABLE_CODE>/<AAAAMMDD>`. O `crew` paraleliza só os nós de um mesmo pipeline;
  `ingestion_workers` do `config.yaml` define os workers.
- O único teste de pular uma tabela é a existência do manifesto da carga
  (`IsIngestionTableLoaded`). `RunPipeline` destrói o store anterior com `tar_destroy()`:
  toda execução da unidade começa do zero.
- Erro em uma tabela não para as outras: `RunPipeline` transforma o erro do `tar_make()` em
  `LOAD_STATUS = "FAIL"` com a mensagem. A task só arquiva os ZIPs quando não há falha.
- A tabela e o mês da unidade são lidos nos nós por `ConfigGet("ingestion_table")`.

### 3.2 `_targets.R` e `Build*`

- `_targets.R` só faz `tar_source()` do `_Setup.R` (com caminho completo), `tar_option_set()`
  com valores diferentes do padrão e a chamada `BuildPipeline()`.
- `BuildPipeline()` junta em `list()`, nesta ordem, as fases `BuildPipelineVerification`,
  `BuildPipelineExtraction`, `BuildPipelinePreparation`, `BuildPipelineIntegration` e
  `BuildPipelineConclusion`, cada elemento com seu comentário `#`. Depois aplica
  `tar_hook_outer(HookOuterOperation(.x))` e só então `tar_hook_before(HookBeforeOperation())`.
  A ordem dos ganchos é obrigatória.
- Cada `BuildPipeline<Fase>()` não tem lógica: atribui `tar_plan()` a `pipeline<Fase>` e
  devolve essa variável.
- Todo nó é escrito como `nome = Funcao(argumento = target)`, com argumentos nomeados, um por
  linha, e o parâmetro com o nome do target que o alimenta. Proibidos nos `Build*`:
  `tar_target()`, `tar_file()`, `format = "file"`, `tar_map()` e ramificação dinâmica.
- Fases: Verification só confere dependências (ZIP, TXT e layout dentro do ZIP, ZIP repetido
  por SHA-256, tabela de destino no Oracle); as demais fases não testam dependências, só fazem.
  Extraction extrai e carrega a tabela bruta; Preparation limpa, tipa, valida, conforma,
  enriquece e perfila; Integration copia para a `_STAGE`, insere na oficial, reconcilia, sela
  e coleta estatísticas; Conclusion publica manifesto e perfil e apaga o que o processo criou.
- Nomes: fase é substantivo (`Extraction`), etapa é o gerúndio do verbo das operações
  (`Extracting`), operação é verbo + objeto (`ExtractSourceDataFile`).

### 3.3 Contrato dos nós

- Todo nó devolve um `tibble`, gravado pelo targets em `parquet` (zstd). Nenhum nó devolve
  caminho de arquivo, conexão, lista solta ou valor escalar.
- O `tibble` de saída traz as chaves `TABLE_CODE` e `DATA_REFERENCIA` (e `TABLE_NAME` quando
  a função a usa), mais as colunas produzidas pela própria função: entra uma tabela, sai a
  tabela enriquecida. Coluna que o consumidor lê precisa existir no produtor.
- Contagens e tamanhos (linhas, bytes, rejeitados) são `integer64` (`bit64`), nunca `double`.
- Tabelas de trabalho no catálogo `qk`: `<TABELA>_RAW`, `_CLEAN`, `_TYPED`, `_AUDIT`,
  `_CONFORMED` e a enriquecida. Todas são apagadas na Conclusion (`DropWorkTables`).

### 3.4 Gravação no Oracle

- A tabela final do DuckDB vai para `BDQ.<TABELA>_STAGE`, sem índices, por `COPY ... (FORMAT
  ORADUCK, CONNECTION 'ora_bulk')`. A `_STAGE` é criada e apagada pelo processo.
- A passagem para a tabela oficial é feita dentro do Oracle, numa única transação PL/SQL
  (`oracle_insert_TABLE_FROM_STAGE.sql`): trava a partição de destino, abre para escrita,
  apaga as linhas daquela partição e faz `INSERT /*+ APPEND */` a partir da `_STAGE`, com os
  índices ativos. `LOAD_MODE = APPEND` usa a partição do mês; `UPSERT` usa a partição única
  `P_ALL`.
- Depois da inserção: reconciliação das contagens, partição em `READ ONLY` e coleta de
  estatísticas.
- `ALTER TABLE ... EXCHANGE PARTITION` é proibido. `UPDATE` ou `DELETE` em tabela de dados
  fora daquele template é defeito.
- Tabelas de registro: `DI_INGEST_RUN` (uma linha por execução de task), `DI_INGEST_MANIFEST`
  (uma linha por entrega de tabela x mês), `DI_INGEST_AUDIT`, `DI_INGEST_MAPPING` e
  `DQ_PROFILE_COLUMN`. DDL em `Sources/`.

### 3.5 Funções congeladas

`IngestCurrent` e tudo o que ela chama diretamente (`ConfigReset`, `ConfigPipeline`,
`ConfigLoad`, `GenerateZipFilesTable`, `DefineIngestCurrent`, `ComposeIngestionTableList`,
`CreateIngestionLock`, `Publish_DI_INGEST_RUN`, `ArchiveCurrentSourceZips`), `RunPipeline` e
`DuckdbGetQueryTemplate` foram escritas ou aprovadas pelo responsável e estão congeladas.
Nelas, o revisor registra apenas erros de programação (Bloqueante, seção 12); desvio de estilo
não vira issue. A correção dessas funções exige diff aprovado pelo responsável, nunca
reescrita.

## 4. Nomes

- Funções R: verbo na forma base + objeto + qualificador, em inglês e PascalCase
  (`ExtractSourceDataFile`, `ReadTableStructureOracle`). Toda função começa com verbo. O mesmo
  verbo agrupa operações da mesma natureza. Predicados começam com `Is`.
- Exceções aceitas: `Config*` (`ConfigGet`, `ConfigSet`, `ConfigDel`, `ConfigReset`,
  `ConfigLoad`, `ConfigList`) e `Publish_<TABELA>` (verbo seguido do nome da tabela).
- Sem prefixo `Ingestion` nas funções. A tecnologia não entra no nome (DuckDB fica neutro),
  exceto `Oracle`, que pode aparecer como qualificador. Funções da camada `gpc.gerais`
  (`Duckdb*`, `Valkey*`) são a exceção técnica.
- Parâmetros sempre em camelCase. snake_case em parâmetro é violação grave
  (`table_name` é proibido; `tableName` é o correto). snake_case só em tags de template,
  chaves do `config.yaml` e chaves `Config*`.
- Variáveis: camelCase, substantivos, objeto + qualificador (`sourceDataFile`, `rawTable`).
  Colunas e campos que espelham o banco ficam em maiúsculas (`ingestionTable$TABLE_CODE`).
- Mesmo objeto, mesmo nome: o parâmetro tem o nome do objeto que recebe; valor transformado
  reaproveita o nome quando o conceito não muda.
- Nomes vazios proibidos: `data`, `temp`, `tmp`, `result`, `res`, `df`, `x`, `val`, `obj`.
- Tabelas: maiúsculas, no formato `<DOMINIO>_<ACAO>_<QUALIFICADOR>`, com prefixo de área:
  `DI_` (ingestão), `DQ_` (qualidade), `CT_` (controle), `ML_` (modelos).
- O termo `Batch` é proibido em nomes, variáveis, colunas, comentários e mensagens. Única
  exceção: a coluna `BATCH_NUM` da `DI_INGEST_MAPPING`. Os termos `TASK` e `CONTEXT` também
  saíram do modelo (sem `ingestionContext`).
- Uma função nomeada por arquivo, com o nome da função: `Funcoes/<Funcao>.R` (projeto) ou
  `gpc.gerais/Funcoes/<Funcao>.R` (gerais).
- Templates SQL: `<duckdb|oracle>_<acao>_<OBJETO>.sql.template`, um por ação. Tags em
  `{{tag_*}}`, inglês e snake_case.

## 5. Código R

### 5.1 Estrutura

- Sem `for`, `while` ou `repeat` para iterar: operações vetoriais, família `apply` ou
  `purrr::map*` com `.x` e `.f` nomeados.
- Nenhuma função nomeada definida dentro de outra. Funções anônimas são permitidas.
- Retorno antecipado em vez de `if/else` aninhado; no máximo dois níveis.
- `if/else` não é expressão de atribuição: valor padrão em um bloco e sobrescrita no `if`.
- Condição composta vira predicados nomeados, um por bloco; o `if` só os combina.
- Comparações entre parênteses e com literal do tipo certo: `(rowCount == 0L)`.
- Todo literal inteiro leva `L` (`1L`, `30L`, `[[1L]]`).
- Grafia: `if(condicao){` e `} else {`, sem espaço entre `if` e o parêntese nem antes da chave.
- Linhas com até 100 colunas, recuo de 2 espaços. Nunca duas linhas em branco seguidas.
- Nunca alinhar `=`: sempre `nome = valor` com um espaço de cada lado, em chamadas, `tibble()`,
  `list()` e `tar_plan()`.
- Chamadas sem `pacote::`. Pacotes carregados no `_Setup.R` com `p_load(..., install = FALSE,
  update = FALSE)`; conflitos resolvidos pelo `conflicted` em
  `gpc.gerais/Sources/ResolveFunctionNameConflict.R`. Sem `box`, sem `library()` espalhado.
- Todo arquivo de função termina, colado à chave final, com as linhas `####`, `## Fim` e `#`,
  sem espaço no fim. Em scripts de nível superior (`_targets.R`, `_Main.R`, `_Setup.R`) há uma
  linha em branco antes desse rodapé.

### 5.2 Forma

- Um passo por bloco: cada atribuição, cálculo ou condição em bloco próprio, com comentário
  `#` e uma linha em branco antes. O cálculo e o `if` que o testa ficam em blocos separados.
- `##` abre cada bloco de primeiro nível (vira caixa no fluxograma do `flow`) e descreve com
  precisão o que o bloco faz de fato; `#` explica passos internos.
- Argumentos nomeados, um por linha, quando a chamada tem mais de um argumento. Chamada com um
  único argumento vai sem o nome, em uma linha (`ConfigGet("path_store")`).
- `return()` explícito no fim, precedido de comentário `#` que diz o que volta.
- `return()` recebe só uma variável (regra grave). Proibido `return(nrow(x))` ou qualquer
  expressão. Permitidos: `return(variavel)`, `return(invisible(variavel))`, `return(TRUE)`,
  `return(FALSE)`, `return(NULL)` e `return(invisible(TRUE))`, esta última a única instrução
  aceita dentro do `return()`, usada direto em função de efeito colateral.
- Contrato simples: função de ação devolve `invisible(TRUE)` ao concluir e `FALSE` quando não
  havia o que fazer; função de leitura devolve o valor, ou `NULL` quando não existe, sem aviso.
- `cli_abort()` com uma única mensagem glue, sem `c()` nem marcadores; valores derivados
  calculados antes, em bloco próprio.

### 5.3 Proibidos

`<<-`, `T`/`F`, `1:length(x)` (usar `seq_along()` ou `seq_len()`), vetor que cresce dentro de
iteração, `data.frame` (usar `tibble`), `sprintf`, `format`, `sub`, `gsub`, `regmatches`,
`saveRDS`/`readRDS`, `suppressWarnings()` sem justificativa de código de terceiros,
`Sys.sleep()` para esperar outro processo, `setwd()`, `rm(list = ls())`, `source()` relativo
dentro de função e `eval(parse(text = ...))`.

### 5.4 Pacotes e desempenho

- Ordem de escolha: função de alto desempenho do conjunto fixo, depois tidyverse, por último
  base.
- `collapse` para agregação e transformação em volume (`funique`, `fnunique`, `fduplicated`,
  `fmatch`); `data.table` como funções (`fifelse`, `fcase`, `fcoalesce`, `rowid`, `fread`);
  `kit` e `cheapr` quando couber; `stringi` para texto em volume (`stri_trim_both`,
  `stri_trans_toupper`, `stri_trans_general(x, "Latin-ASCII")`); `grepl()` para teste de
  padrão. O objeto de tabela continua `tibble`.
- Transformação de dados em volume roda no DuckDB, não no R. O R orquestra.

### 5.5 Robustez

- O código não emite aviso. Validar antes de converter (`grepl()` antes de `as.integer()`),
  de modo que a conversão nunca encontre valor inválido.
- Validar argumentos de função pública na entrada, quando a entrada impede a operação, com
  `cli_abort(..., call = caller_env())`.
- Nenhum erro engolido: `tryCatch` ou `try_fetch` só para acrescentar contexto, registrar ou
  limpar recursos, sempre repassando o erro. Exceção desenhada: `RunPipeline` converte o erro
  do `tar_make()` em `FAIL` da tabela.
- Recursos abertos (trava, arquivo, variável de ambiente) fechados com `on.exit(..., add =
  TRUE)` logo após a criação.
- Nada depende do estado da sessão do usuário: diretório corrente, objetos globais, opções não
  definidas no setup.
- Datas do Oracle chegam como `POSIXct`: converter com `as_date(x, tz = "UTC")`, nunca `ymd()`.
- Nomes de colunas vindos de arquivo: sem acento (Latin-ASCII), em maiúsculas, e duplicados com
  sufixo `_1`, `_2`, ... em todas as ocorrências.

## 6. Banco de dados: regras comuns

- Conexão nunca em variável (regra grave). Toda chamada recebe a conexão direto da função de
  conexão: `dbExecute(conn = DuckdbConnection(), ...)`, `ValkeyConnection()$HGET(...)`.
  `con <- DuckdbConnection()` é violação. Só a própria função de conexão usa variável.
- Nunca RDS. Configuração e objetos: `Config*`. Dados fora da base oficial: DuckDB, catálogo
  `qk`. Resultado corporativo: Oracle. `qs2` só sem alternativa.
- Leitura em dbplyr: `Db("TABELA")` para Oracle e `tbl()` para DuckDB, encerrando com
  `collect()` ou `pull()`. Template `<oracle|duckdb>_select_*` só quando o dbplyr não atende de
  forma otimizada. `Db()` usa o driver da option; `driverOracle = "duckdb_oraduck"` só em casos
  específicos (tabelas de sistema do Oracle, como `ALL_TABLES`).
- SQL por template: `DuckdbExecuteTemplate(fileTemplate = , tagsTemplate = )` e
  `DuckdbGetQueryTemplate(...)` no DuckDB; `DuckdbOracleExecuteTemplate(fileTemplate = ,
  tagsTemplate = )` e `DuckdbOracleQueryTemplate(...)` no Oracle. Montar o SQL fora dessas
  funções é violação: `DuckdbExecute(TemplateRender(...))`,
  `DuckdbOracleExecute(TemplateRender(...))` e `DuckdbOracleQuery(TemplateRender(...))`.
- Gravação de `tibble` só com `DuckdbWriteTable(tableCatalog = , tableName = , tableValue = ,
  truncate = )`. Nunca montar literal SQL com valores (`deparse`, `paste` de valores, hex,
  aspas escapadas à mão).
- Valores de tag entram no SQL como texto. Só recebem valores já validados ou vindos do
  próprio processo (nome de tabela do dicionário, data do mês). Valor vindo de arquivo de
  origem em tag é risco de injeção (Bloqueante).
- Leitura não cria nada. `CREATE TABLE` das tabelas permanentes fica em script próprio em
  `Sources/`, executado uma vez; nenhuma função cria tabela permanente.
- Antes de cada nó, `HookBeforeOperation` limpa o cache do cliente Quack
  (`DuckdbClearCache`): outro processo não vê tabela nova sem isso. O Quack não aceita
  parâmetros vinculados (`params`) no DBI.
- DDL alinhado: nome da coluna com recuo de 2, tipo numa coluna fixa e `NOT NULL`/`DEFAULT
  NULL` alinhados.
- Colunas `*_AT` (`CREATED_AT`, `UPDATED_AT`, `AUDITED_AT`) são proibidas, assim como
  qualquer coluna, argumento ou campo que não foi pedido.

## 7. Oracle 19.32 EE

- SQL nativo do Oracle 19 nos templates `oracle_*`: um único comando sem `;` final ou um único
  bloco PL/SQL terminado em `END;`. Executado por `DuckdbOracleExecuteTemplate()` (comando) ou
  `DuckdbOracleQueryTemplate()` (consulta), que montam o SQL do template e o enviam por
  `DuckdbOracleExecute()` e `DuckdbOracleQuery()`, que dobram as aspas simples.
- A extensão faz commit ao fim de cada chamada; não existe transação entre chamadas. Operação
  que precisa ser atômica fica num único bloco PL/SQL.
- Pelo catálogo `ora`, só `SELECT`. Escrita em massa só pelo `COPY` do `oraduck` para a
  `_STAGE`. Exceção: o `INSERT ... SELECT` pelo `ora` nas tabelas de registro
  `DI_INGEST_AUDIT` e `DQ_PROFILE_COLUMN` (templates `duckdb_insert_*`).
- Tipos aceitos nas tabelas: `NUMBER(p,s)` com precisão e escala sempre declaradas (inteiro
  com escala 0), `VARCHAR2(n)` sempre com tamanho, `CHAR(n)` (raro), `DATE` e `TIMESTAMP(6)`
  (raro). JSON fica em `BLOB` com `CHECK (... IS JSON)`, como a Oracle recomenda no 19c
  (`TOP_VALUES` e `CATEGORY_VALUES` da `DQ_PROFILE_COLUMN`). Não existem no projeto: `FLOAT`,
  `NUMBER` sem precisão, `NVARCHAR2`, `NCHAR`, `BINARY_FLOAT`, `BINARY_DOUBLE`, `CLOB`, `LONG`,
  `RAW`, `XMLTYPE`. Código que trata esses tipos é código morto.
- Oracle 19 não tem `CREATE TABLE IF NOT EXISTS` nem tipo `BOOLEAN` em SQL. Criação condicional
  é bloco PL/SQL que consulta o dicionário.
- Partition: as tabelas de dados são particionadas (mês em `DATA_REFERENCIA` ou `P_ALL`). DML
  sobre partição usa `PARTITION FOR (DATE '...')` ou `PARTITION (P_ALL)`; partição selada fica
  `READ ONLY` e só é reaberta pelo template de carga.
- Advanced Compression: a compressão é da tabela; o processo não altera a compressão. `INSERT
  /*+ APPEND */` é carga direta: a sessão não lê a tabela antes do `COMMIT` (ORA-12838).
- Identificadores sem aspas duplas; variáveis PL/SQL com prefixo `v_`.
- Nenhum nome de banco, servidor, usuário ou senha em código, template ou dado de teste.
- Toda tabela no SQL qualificada pelo schema (`BDQ.<TABELA>`).

## 8. DuckDB 2.0.1 e Quack

- Toda tabela qualificada pelo catálogo: `qk.main.<TABELA>`, `im.main.CT_CONFIG_STORE`.
  Sem catálogo, o DuckDB usa o catálogo padrão da conexão, o que é defeito.
- O comportamento de função, cláusula ou extensão é conferido na documentação oficial do
  DuckDB 2.0.1 antes de ser afirmado ou usado. Recurso de versão posterior é defeito.
- Extensões já vêm carregadas pelo startup do servidor; o código não faz `INSTALL` e não
  depende de rede.
- Leitura do TXT de origem: UTF-8, delimitador `;`, linhas numeradas (`LINE_NUMBER`), sem
  descarte silencioso de linhas. A contagem lida pelo DuckDB é comparada com
  `CountLinesTxt()`.
- Lambdas em consultas enviadas ao Quack são evitadas (limitação conhecida); usar `unnest` e
  listas de structs.
- Tabelas de trabalho criadas com `CREATE OR REPLACE` no `qk` e apagadas na Conclusion.
- Cabeçalho de arquivo entre `/*` e `*/` (pode ter acentos); comentários no SQL sem acento.

## 9. Configuração (`Config*`) e Valkey

- Parâmetros de execução vêm do `config.yaml`, lido por `ConfigPipeline()`. Valores de
  execução são lidos com `ConfigGet()` e gravados com `ConfigSet()`.
- Contrato: `ConfigSet(configKey, configValue)` grava e devolve `invisible(TRUE)`;
  `ConfigSet` com `NULL` apaga; `ConfigGet` de chave inexistente ou inválida devolve `NULL`,
  sem aviso; `ConfigDel` devolve `FALSE` quando a chave não existe. As funções só abortam em
  erro do banco.
- Chave normalizada por `ConfigNormalizeName()` (snake_case). `CT_CONFIG_STORE` tem só
  `CONFIG_KEY` como chave: sem namespace.
- Camada de acesso única: só `ConfigStoreRead`, `ConfigStoreWrite`, `ConfigStoreRemove` e
  `ConfigStoreReset` (e suas variantes `*Duckdb`/`*Valkey`) tocam o armazenamento. O roteador
  escolhe pela variável `R_DB_KEY_VALUE` (`duckdb` ou `valkey`).
- Valkey: hash `CONFIG_STORE`, valores serializados com `object_to_bin()` do `redux`. Sem
  `KEYS *` (usar `SCAN`/`HSCAN`), sem `FLUSHALL` no código R, sem conexão em variável. `DEL`
  ou `UNLINK` só na chave do projeto.

## 10. Arquivos e disco

- Nenhum arquivo, pasta ou objeto é gravado em disco fora de local autorizado. Locais
  autorizados: store do targets da unidade, `<store>/logger/pipeline.log`,
  `<store>/extracted_txt` (extração do ZIP, apagada pelo nó `RemoveExtractedTxt` depois dos
  nós que leem os TXT), pasta de backup do `config.yaml` e a trava da ingestão. Qualquer outro
  caminho é Bloqueante.
- O que o processo cria, o processo remove: TXT extraído, tabelas de trabalho no `qk` e a
  `_STAGE` no Oracle.
- ZIP lido só com o pacote `zip` (`zip_list`, `unzip`). Nomes dos arquivos no ZIP pelo padrão
  do `config.yaml`: `<table_code>_<AAAAMMDD>.txt` e `<table_code>_<AAAAMMDD>_layout.txt`, com o
  código em minúsculas.
- Tipos do layout: o `TIPO` do layout define o tipo da coluna no DuckDB e corresponde ao do
  Oracle. Consultar esta tabela antes de implementar leitura, conversão ou carga:

  | Layout TXT (`TIPO`, `TAM`, `DEC`, `FORMATO`) | DuckDB          | Oracle                        |
  |----------------------------------------------|-----------------|-------------------------------|
  | `CARACTER`, `TAM` n                          | `VARCHAR`       | `VARCHAR2(n)` (`CHAR(n)`, raro) |
  | `NUMERICO`, `TAM` p, `DEC` 0 (inteiro)       | `DECIMAL(p,0)`  | `NUMBER(p,0)`                 |
  | `NUMERICO`, `TAM` p, `DEC` s                 | `DECIMAL(p,s)`  | `NUMBER(p,s)`                 |
  | `DATA`, `FORMATO` `YYYYMMDD`                 | `DATE`          | `DATE`                        |
  | `DATAHORA`, `FORMATO` `DD/MM/YYYY HH24:MI:SS.FF` | `TIMESTAMP` (microssegundos) | `TIMESTAMP(6)`   |
- Caminhos de produção completos (`/soft/bdq/link/ufrgs/...`), nunca relativos ao diretório
  corrente dentro de funções.

## 11. Comentários, mensagens e documentação

- Comentários impessoais, formais e sem acentos. Um comentário por bloco, descrevendo o
  propósito real do bloco. Comentário trocado, obsoleto ou que descreve outra coisa é defeito.
- Mensagens ao usuário (`cli_abort`, `cli_warn`, `cli_inform`, `MESSAGE` gravado no banco)
  com acentuação correta do português.
- Cabeçalho roxygen2 só é escrito quando o responsável pede. A ausência de cabeçalho não é
  defeito; cabeçalho existente que contradiz o código é.
- Documentação (`docs/`, README, plano) só é gerada quando pedida.
- Nenhuma referência a IA, Claude, Codex ou ferramentas de geração de código em arquivos do
  projeto, comentários, mensagens ou logs. A única exceção é este AGENTS.md.

## 12. Severidade

| Nível | Quando usar | Equivalente |
|---|---|---|
| Bloqueante | Erro de lógica, script que falha, perda ou duplicação de dados, reexecução que corrompe, erro engolido, risco de injeção ou segurança, gravação em local não autorizado, `EXCHANGE`, Python, dependência de rede | P0 |
| Obrigatório | Violação de regra deste arquivo, contrato quebrado entre nós, caso-limite não tratado (NA, vazio, chave duplicada), nome que engana, aviso emitido, recurso não liberado | P1 |
| Sugestão | Desempenho com evidência, simplificação que preserva comportamento | P2 |
| Verificar | Suspeita que depende de contexto não visto; dizer o que precisa ser conferido | P2 |

Todo achado Bloqueante ou Obrigatório deve ser reportado. Não fabricar problemas: se o
código está correto, dizer que está.

## 13. Registro de achados em issues

Cada problema vira uma issue própria no repositório `JoaoSabby/gpc.ingestion`. Antes de
abrir, procurar issue aberta com o mesmo arquivo e a mesma regra; se existir, comentar nela
em vez de duplicar. O revisor não corrige o código, não abre pull request e não altera
branches. Se a ferramenta de revisão não puder abrir issue, o comentário no pull request usa
exatamente o mesmo formato, para ser convertido em issue.

**Título:** `[<Severidade>] <arquivo>: <resumo curto do problema>`

**Corpo:**

```markdown
**Arquivo:** `Funcoes/LoadSourceData.R:42`
**Regra violada:** AGENTS.md seção 5.2, return() só com variável
**Severidade:** Obrigatório (P1)

**Evidência**
Trecho citado do código, com o commit revisado (hash curto).

**Impacto**
O que quebra, em que entrada ou cenário, e a consequência (dados, reexecução, contrato).

**Correção sugerida**
A menor mudança que resolve, descrita em texto ou num trecho curto.

**Origem**
Pull request ou commit em que o problema foi visto.
```

Regras do registro:

- Um problema por issue; o mesmo defeito repetido em vários arquivos pode ir numa issue só,
  com todas as linhas listadas.
- `arquivo:linha` sempre com a linha do commit revisado.
- Separar fato do código, inferência e pergunta. Inferência é marcada como tal.
- Afirmação sobre pacote, driver ou banco cita a documentação oficial ou o teste que a
  confirma.
- Issue em função congelada (seção 3.5) só para erro de programação.
- Labels, quando o repositório as tiver: a severidade (`bloqueante`, `obrigatorio`,
  `sugestao`, `verificar`).

## 14. Como revisar

1. **Macro primeiro.** Seguir o fluxo de ponta a ponta: `_Main.R` → `IngestCurrent` →
   `RunPipeline` → `_targets.R` → `BuildPipeline` → fases → nós → templates. Conferir a
   relação entre funções, os parâmetros de entrada, os retornos e se o objetivo de cada passo
   é atingido. Conferir que cada coluna lida por um nó é produzida pelo nó anterior.
2. **Reexecução.** Para cada passo que grava fora do store, responder: o que acontece se ele
   falhar no meio e a unidade rodar de novo? Duplica, perde, ou deixa resto?
3. **Micro depois.** Linha a linha: erros de programação, casos-limite (NA, `NULL`, vetor
   vazio, tabela sem linhas, chave duplicada, data inválida, arquivo ausente, contagem acima
   de 2^31), tipos e classes, avisos possíveis, regras deste arquivo.
4. **SQL.** Cada template: sintaxe válida na versão-alvo, catálogo ou schema em toda tabela,
   tags todas preenchidas pelo chamador e todas usadas pelo template, ausência de injeção.
5. **Lente adversarial.** Qual é o incidente de produção mais provável? O que o autor supôs
   sem validar? O que acontece com o volume real de produção?

## 15. Checklist de revisão

Arquitetura e fluxo

- [ ] Fluxo `_Main.R` → task → `RunPipeline` → fases → nós coerente e sem passos órfãos
- [ ] `_targets.R` só com setup, `tar_option_set()` não padrão e `BuildPipeline()`
- [ ] Fases na ordem Verification, Extraction, Preparation, Integration, Conclusion; ganchos
      `tar_hook_outer` antes de `tar_hook_before`
- [ ] `Build*` sem lógica; nós `nome = Funcao(argumento = target)`, sem `tar_target`,
      `tar_file`, `format = "file"`, `tar_map` ou `pattern`
- [ ] Uma função por passo; nenhum nó que só lê um campo ou guarda definição
- [ ] Verification só confere dependências; as demais fases não testam dependências
- [ ] Todo nó devolve `tibble` com `TABLE_CODE` e `DATA_REFERENCIA`; colunas lidas existem no
      produtor
- [ ] Pulo só por manifesto existente; store destruído antes de cada execução da unidade
- [ ] Erro de uma tabela vira `FAIL` sem parar as outras; ZIPs só arquivados sem falha

Dados e banco

- [ ] Conexão nunca guardada em variável
- [ ] Nenhum RDS; configuração em `Config*`, dados em `qk`, resultado em Oracle
- [ ] Oracle: `_STAGE` sem índices, `COPY` oraduck, `INSERT` numa única transação PL/SQL; sem
      `EXCHANGE`; sem outro `UPDATE`/`DELETE` em tabela de dados
- [ ] Reexecução não duplica nem perde linhas; reconciliação das contagens presente
- [ ] Tipos Oracle só `NUMBER(p,s)`, `VARCHAR2(n)`, `CHAR(n)`, `DATE`, `TIMESTAMP(6)`,
      `BLOB` (JSON)
- [ ] Tabelas qualificadas (`qk.main.`, `im.main.`, `BDQ.`); templates `oracle_*` com um
      comando sem `;` ou um bloco PL/SQL
- [ ] SQL só por template (`DuckdbExecuteTemplate`, `DuckdbGetQueryTemplate`,
      `DuckdbOracleExecuteTemplate`, `DuckdbOracleQueryTemplate`); `tibble` só por
      `DuckdbWriteTable`; nenhum literal SQL montado com valores; nenhum `TemplateRender()`
      passado a `DuckdbExecute`, `DuckdbOracleExecute` ou `DuckdbOracleQuery`
- [ ] Valores de tag validados; nada vindo do arquivo de origem entra cru no SQL
- [ ] Contagens e tamanhos em `integer64`
- [ ] Sem colunas `*_AT`, sem campo, argumento ou coluna não pedidos
- [ ] Recurso documentado na versão-alvo (DuckDB 2.0.1, Oracle 19.32)

Código R

- [ ] Funções verbo + objeto (+ qualificador) em PascalCase; parâmetros em camelCase
- [ ] Sem `Batch` (exceto `BATCH_NUM`), sem `TASK`/`CONTEXT`, sem nomes vazios
- [ ] Sem `for`/`while`/`repeat`, sem função nomeada dentro de função
- [ ] Sem `data.frame`, `sprintf`, `format`, `sub`, `gsub`, `regmatches`, `<<-`, `T`/`F`,
      `1:length`
- [ ] Literais inteiros com `L`; comparações entre parênteses
- [ ] `=` nunca alinhado; `if(...){` sem espaços; linhas até 100 colunas; nunca duas linhas
      em branco seguidas
- [ ] Um passo por bloco com comentário; `##` nos blocos de primeiro nível
- [ ] Argumentos nomeados um por linha; chamada de um argumento sem nome
- [ ] `return()` só com variável, ou `TRUE`/`FALSE`/`NULL`/`invisible(TRUE)`, com comentário
      antes
- [ ] `cli_abort` com mensagem glue única; nenhum erro engolido; nenhum aviso emitido
- [ ] Recursos liberados com `on.exit(..., add = TRUE)`
- [ ] Rodapé `####` / `## Fim` / `#` em todo arquivo
- [ ] Chamadas sem `pacote::`; pacotes de alto desempenho quando houver equivalente

Arquivos, texto e segurança

- [ ] Nenhuma gravação em disco fora dos locais autorizados; temporários removidos
- [ ] Comentários sem acento; mensagens ao usuário com acento
- [ ] Nenhuma referência a IA em arquivos do projeto
- [ ] Nenhum nome de banco, servidor, usuário, senha ou dado real em código ou teste
- [ ] Sem Python, sem instalação ou download em tempo de execução
- [ ] Funções congeladas só com correção de bug
