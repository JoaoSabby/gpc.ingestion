# Testes do Passo 0

Estes scripts cobrem os itens do Passo 0 (seção 13 do plano). O item 2 (DDL e PL/SQL pela extensão `oracle`) ainda não tem script: a função da extensão precisa ser confirmada antes.

**Regra:** os scripts só rodam quando o responsável pedir. Nada roda automaticamente.

## Pré-requisitos

**Pacotes R:** `DBI`, `zip`, `digest`, `autometric` e `yaml`.

**Extensões DuckDB:** `oracle`, `oraduck`, `zipfs`, `encodings`, `excel` e `json`.

**Funções de conexão:** os scripts usam `DuckdbConnection()`, `DuckdbExecute()` e `DuckdbGetQuery()` da pasta `gpc.gerais/Funcoes`. Essa pasta fica em `R_DIR_GERAIS`, por padrão `/soft/bdq/link/ufrgs/gpc.gerais/Funcoes`.

**Tabelas no Oracle de teste** (criadas uma vez pelo DBA, no schema BDQ; no ambiente de `docker/compose.yaml`, o `docker/teste/preparar_teste.R` já as cria):

```sql
CREATE TABLE BDQ.TST_BLOB_DESTINO (
  ID_TESTE VARCHAR2(36) NOT NULL,
  PAYLOAD  BLOB
);

CREATE TABLE BDQ.TST_COPY_DESTINO (
  ID              NUMBER(10),
  NOME            VARCHAR2(100),
  DATA_REFERENCIA DATE,
  VALOR           NUMBER(12,2)
);
```

## Ordem de execução

| Ordem | Script | O que confirma |
| --- | --- | --- |
| 1 | `SandBox/01_oracle_blob.R` | a extensão `oracle` grava e lê BLOB em `ora.BDQ` |
| 2 | `SandBox/02_zipfs_store_rejects.R` | a extensão `zipfs` lê TXT dentro do ZIP e `store_rejects` separa as linhas com erro |
| 3 | `SandBox/03_autometric_on_exit.R` | o `autometric` grava a telemetria dentro do `on.exit()`, mesmo com erro |
| 4 | `SandBox/04_ora_leitura_nativa.R` | `oracle_query()` executa SQL nativo do Oracle e devolve o resultado ao DuckDB |
| 5 | `SandBox/05_oraduck_copy.R` | `COPY ... (FORMAT ORADUCK)` grava em tabela sem índice, com contagem, soma e data conferidas |
| 6 | `SandBox/06_cp1252_encodings.R` | a releitura de TXT em CP1252 mantém os acentos e o número da linha |
| 7 | `SandBox/07_uuidv7.R` | `uuidv7()` gera identificadores UUIDv7 válidos e sem repetição |
| 8 | `SandBox/08_leitura_csv_json_xlsx_yaml.R` | CSV, JSON e XLSX são lidos pelo DuckDB, e YAML pelo pacote `yaml` |

## Como executar

No terminal, a partir da pasta `gpc.ingestion`:

```bash
Rscript SandBox/01_oracle_blob.R
Rscript SandBox/02_zipfs_store_rejects.R
Rscript SandBox/03_autometric_on_exit.R
Rscript SandBox/04_ora_leitura_nativa.R
Rscript SandBox/05_oraduck_copy.R
Rscript SandBox/06_cp1252_encodings.R
Rscript SandBox/07_uuidv7.R
Rscript SandBox/08_leitura_csv_json_xlsx_yaml.R
```

Cada script termina com uma linha clara. Se passar, ela começa com `TESTE NN OK`. Se falhar, começa com `TESTE NN FALHOU`, seguida do motivo.

## O que me enviar

Envie uma mensagem para cada script no formato abaixo, colando a linha final do terminal:

- Passou: `Resultado 01: OK`
- Falhou: `Resultado 01: FALHOU` seguido da mensagem de erro completa

Troque `01` pelo número do script (`02`, `03` etc.).

Se um script falhar, não é preciso rodar os seguintes até que ele seja corrigido.

## Pontos de atenção

- O script 02 conta as rejeitadas numa segunda consulta: a tabela `reject_errors` só existe depois da leitura com `store_rejects`.
- O script 03 para se o pacote `autometric` não estiver instalado. Isso é esperado, não é erro do teste.
- O script 04 cobre só a leitura. DDL e PL/SQL pela extensão `oracle` ficam para um script próprio, depois da confirmação da função.
- Os scripts 05 e 08 criam e removem dados de teste no Oracle e no DuckDB. Não usar em tabelas de produção.
