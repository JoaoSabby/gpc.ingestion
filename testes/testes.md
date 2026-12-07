# Testes do Passo 0

Estes scripts cobrem três itens do Passo 0 (seção 13 do plano). Os demais itens do Passo 0 ainda não foram cobertos.

**Regra:** os scripts só rodam quando o responsável pedir. Nada roda automaticamente.

## Pré-requisitos

**Pacotes R:** `DBI`, `zip`, `digest` e `autometric`.

**Funções de conexão:** os scripts usam `DuckdbConnection()`, `DuckdbExecute()` e `DuckdbGetQuery()` da pasta `gpc.gerais/Funcoes`. Essa pasta fica em `R_DIR_GERAIS`, por padrão `/soft/bdq/link/ufrgs/gpc.gerais/Funcoes`.

**Tabela no Oracle de teste** (criada uma vez pelo DBA, no schema BDQ):

```sql
CREATE TABLE BDQ.TST_BLOB_DESTINO (
  ID_TESTE VARCHAR2(36) NOT NULL,
  PAYLOAD  BLOB
);
```

## Ordem de execução

| Ordem | Script | O que confirma |
| --- | --- | --- |
| 1 | `testes/01_oracle_blob.R` | a extensão `oracle` grava e lê BLOB em `ora.BDQ` |
| 2 | `testes/02_zipfs_store_rejects.R` | a extensão `zipfs` lê TXT dentro do ZIP e `store_rejects` separa as linhas com erro |
| 3 | `testes/03_autometric_on_exit.R` | o `autometric` grava a telemetria dentro do `on.exit()`, mesmo com erro |

## Como executar

No terminal, a partir da pasta `gpc.ingestion`:

```bash
Rscript testes/01_oracle_blob.R
Rscript testes/02_zipfs_store_rejects.R
Rscript testes/03_autometric_on_exit.R
```

Cada script termina com uma linha clara. Se passar, ela começa com `TESTE NN OK`. Se falhar, começa com `TESTE NN FALHOU`, seguida do motivo.

## O que me enviar

Envie uma mensagem para cada script no formato abaixo, colando a linha final do terminal:

- Passou: `Resultado 01: OK`
- Falhou: `Resultado 01: FALHOU` seguido da mensagem de erro completa

Troque `01` pelo número do script (`02`, `03`).

Se o script 01 falhar, não é preciso rodar os seguintes até que ele seja corrigido.

## Pontos de atenção

- O script 02 depende de as tabelas `reject_errors` existirem na mesma consulta. Se ele falhar com "table does not exist", a mensagem mostra isso, e eu ajusto.
- O script 03 para se o pacote `autometric` não estiver instalado. Isso é esperado, não é erro do teste.
