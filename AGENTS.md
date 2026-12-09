# AGENTS.md: regras de implementação e revisão do gpc.ingestion

O objetivo é um só: a importação mensal funcionar sem erros e poder ser reexecutada sem prejuízo. O projeto é simples e deve continuar simples. A referência de arquitetura, nomes, tabelas e templates é o [plano de produção](plano_producao.md); este arquivo traz as regras para escrever e revisar o código. Em caso de divergência entre código e plano, o plano vale; se o plano estiver errado, a divergência é apontada, não contornada.

## 1. Ambiente de destino

- O servidor recebe o projeto só por `git clone`. Não há internet, exceto o GitHub.
- A execução não instala nem baixa nada: sem `INSTALL` de extensão, sem `install.packages()`, sem download.
- R 4.6.1, DuckDB 2.0.1 e as extensões `oracle`, `oraduck` e `encodings` já estão instalados e carregados pelo `duckdb_client_startup.sql`.
- `DuckdbConnection()`, `DuckdbExecute()`, `DuckdbGetQuery()`, `TemplateRead()` e `TemplateRender()` (em `gpc.gerais`) existem, estão testadas e não são alteradas aqui.
- Catálogos: `im` (em memória, padrão da conexão), `dk` (DuckDB nativo), `ora` (extensão oracle) e `ora_bulk` (secret do oraduck).
- O projeto é inteiramente em R e SQL.

## 2. Fluxo (resumo do plano)

- Escopo: importação mensal de todas as tabelas dos dois ZIPs. As tabelas já existem no Oracle. Os registros de origem só são acrescentados.
- Mês: consecutivo, decidido por `DI_LOAD_RUN` (seção 5 do plano).
- Fases Ingestion, Transformation e Serving; etapas e passos da seção 6 do plano. Cada passo é um `tar_target` por tabela e uma função `Ingestion*`.
- Todo passo de tabela roda dentro de `IngestionRunStep()`, que grava `START`, `COMPLETE` ou `FAIL` no manifesto e repassa o erro.
- `tar_option_set(error = "trim")`: erro em uma tabela não para as outras. A reexecução continua do passo que falhou.
- Todo passo que grava fora do store pode ser repetido sem duplicar dados (seção 7 do plano).

## 3. Código R

**Nomes**

- Funções: verbo + objeto + qualificador, em inglês e PascalCase. As funções exclusivas do projeto levam o prefixo `Ingestion` antes do verbo (`IngestionExtractTxt`). O mesmo verbo para operações da mesma natureza.
- Variáveis e argumentos: inglês, camelCase, substantivos.
- Uma função nomeada por arquivo, em `Funcoes/<NomeDaFuncao>.R`.

**Estrutura**

- Sem `for`, `while` ou `repeat` para iterar: operações vetoriais, família `apply` ou `purrr::map*`.
- Nenhuma função nomeada definida dentro de outra. Funções anônimas são permitidas.
- Retorno antecipado em vez de `if/else` aninhado.
- Sem `<<-`, `T`/`F`, `1:length(x)` (usar `seq_along()`) e vetor crescendo em iteração.
- Dependências explícitas: `pacote::funcao()` ou `@importFrom`.
- Grafia: `if(cond){`, sem espaço antes do parêntese nem antes da chave; `} else {`.
- Linhas de código com até 100 colunas; recuo de 2 espaços.
- Todo arquivo de função termina, logo após a chave final, com as linhas `####`, `## Fim` e `#`.

**Robustez**

- Validar argumentos na entrada e falhar cedo com `cli::cli_abort()`, com `call = rlang::caller_env()`.
- Nenhum erro engolido: `tryCatch` só para acrescentar contexto, registrar ou limpar recursos, e sempre repassando o erro.
- Recursos abertos fechados com `on.exit(..., add = TRUE)`.
- Nada depende de estado da sessão do usuário.

**Documentação**

- Toda função: cabeçalho roxygen2 nesta ordem: `@title`, `@usage`, `@description` (com o selo de ciclo de vida), `@details`, `@section Estrutura da Função:` (`flow_view` com `prefix = "##"`), `@section Funções Chamadas:` (`flow_view_deps`), `@section Ciclo de Vida:`, `@param`, `@returns`, `@family` (fase do processo: Orchestration, Ingestion, Transformation ou Serving; Funções Gerais em `gpc.gerais`), `@seealso`, `@references`, `@author`, `@examples`, `@importFrom` e `@export`.
- `@author` seguido somente da linha `{{< include /authors/authors.qmd >}}`.
- Scripts de nível superior (`_Main.R`, `_targets.R`): cabeçalho de arquivo com `@title`, `@description`, `@details`, `@references`, `@md` e `@author`.
- Comentários: `##` dá o título de cada bloco no primeiro nível da função (vira caixa do fluxograma); `#` explica passos internos. Impessoais, formais e **sem acentos**. Acentos só nos cabeçalhos.

**Pastas**

- `Funcoes/` (funções do projeto), `Sources/` (DDL e demais fontes), `SandBox/` (scripts de verificação), `docs/` (livro Quarto), `gpc.gerais/Funcoes/` e `gpc.templates/` (cópias com destino nas pastas de mesmo nome do servidor).

## 4. SQL (templates em `gpc.templates`)

- Um template por ação, nomeado como no plano (seção 9). Cabeçalho de arquivo entre `/*` e `*/`; comentários sem acentos.
- Tags: `{{tag_*}}`, em inglês e snake_case.
- Toda tabela qualificada pelo catálogo: `dk.main.TABELA`, `ora.BDQ.TABELA`. Sem catálogo, o DuckDB usa `im`.
- `oracle_*`: SQL nativo do Oracle 19, com um único comando sem `;` final ou um único bloco PL/SQL. Roda por `DuckdbOracleExecute()` ou `DuckdbOracleQuery()`, que dobram as aspas simples.
- Pelo catálogo `ora`, só `SELECT` e `INSERT`. `UPDATE` e `DELETE` (só em tabelas `DI_*`) vão por `oracle_execute`.
- Nenhum `UPDATE` ou `DELETE` em tabelas de dados. A carga só insere.
- Oracle 19 não tem `CREATE TABLE IF NOT EXISTS`: criação condicional vai em bloco PL/SQL que consulta o dicionário.
- `COPY` oraduck: `COPY (SELECT …) TO 'BDQ.<T>_LOAD' (FORMAT ORADUCK, CONNECTION 'ora_bulk')`, com `CAST` para `UUID` e `TIMESTAMPTZ`. A `_LOAD` não tem índice.
- Variáveis em PL/SQL: prefixo `v_` + classe + objeto (`v_n_rows`). Nenhum identificador entre aspas.

## 5. Normas

Os termos e suas referências estão na seção 3 do plano. Em código: identificadores UUIDv7 (RFC 9562), instantes `TIMESTAMP WITH TIME ZONE` (RFC 3339), estados de passo da OpenLineage (`START`, `COMPLETE`, `FAIL`), tipos de validação da ISO/IEC 25012 e reconciliação R1 a R4 (BCBS 239, princípio 3).

## 6. Proibido

- Executar o pipeline contra o ambiente de produção como forma de teste.
- Dependência de internet, instalação ou download em tempo de execução.
- Arquivos temporários deixados para trás: o que o processo cria, o processo remove.
- Nome do banco ou dado real em objetos, código ou dados de teste.
- Menção a ferramentas de geração de código em arquivos, comentários, cabeçalhos ou mensagens de log.
- Abstração, parâmetro ou camada que o plano não pede.

## 7. Antes de abrir o pull request

1. Todo arquivo `.R` passa no `parse()`.
2. Conferir o próprio código contra as seções 3 a 6 deste arquivo.
3. Descrever no PR os passos afetados e o que não foi executado.

## 8. Ciclo de revisão

1. Cada mudança chega por pull request, que recebe revisão automática.
2. Achado confirmado é corrigido no mesmo pull request, e a revisão é pedida de novo sobre o código atualizado.
3. Achado que dependa de decisão do responsável fica registrado no pull request, sem contorno.
4. A segunda revisão só começa com a primeira limpa. Qualquer alteração posterior invalida as duas, e o ciclo recomeça.
5. A mudança está pronta com duas revisões limpas sobre o mesmo commit.

## Code Review Rules

Revise o pull request contra o plano de produção e as seções 1 a 6 deste arquivo. Revise o fluxo de ponta a ponta: de `_Main.R` ao `FINISH_RUN`, os contratos entre passos e o que acontece em uma reexecução. Trate como **P0**:

1. Passo que, repetido após um erro, duplica ou perde dados no Oracle ou no DuckDB.
2. Erro engolido: falha que não chega ao `targets` ou não fica registrada no manifesto.
3. `UPDATE` ou `DELETE` em tabela de dados.
4. Código fora de R e SQL; dependência de internet, instalação ou download em tempo de execução.

Trate como **P1**:

1. `for`, `while` ou `repeat` para iterar em R.
2. Função nomeada dentro de outra, mais de uma função nomeada por arquivo, ou arquivo com nome diferente da função.
3. Cabeçalho roxygen2 ausente ou incompleto em função; cabeçalho de arquivo ausente em script ou template.
4. Comentário com acento, bloco de código sem comentário, ou `if (` e `) {` com espaço.
5. Tabela sem catálogo no SQL; comando Oracle fora de `DuckdbOracleExecute()` ou `DuckdbOracleQuery()`.
6. Passo de tabela fora de `IngestionRunStep()`, ou sem `LOAD_STEP` e `LOAD_STATUS` no manifesto.
7. Reconciliação (R1 a R4) ausente no passo indicado pelo plano.
8. `COPY` oraduck sem `CAST` para `UUID` ou `TIMESTAMPTZ`; `_LOAD` com índice.
9. Nome de passo, função, template ou tag diferente do plano.
10. Validação de argumento ausente em função pública; recurso aberto sem `on.exit()`.
11. Abstração, parâmetro ou camada que o plano não pede.
12. Menção a ferramentas de geração de código em arquivos do repositório.
13. Arquivo temporário ou tabela de trabalho que o processo não remove.
