# Servidores Quack do DuckDB

Esta pasta guarda os scripts que sobem os dois servidores Quack usados pelo projeto no
HPC. Cada servidor é um processo `duckdb` que publica uma base pelo protocolo Quack, e as
sessões cliente (R, Python, DBeaver) se conectam a ele por `ATTACH`.

| Servidor | Base | Porta | Catálogo no cliente |
| :--- | :--- | :--- | :--- |
| `qk` | arquivo nativo do DuckDB (`DUCKDB_QK_DATABASE`) | 9494 | `qk` |
| `im` | base em memória, perdida a cada reinício | 9696 | `im` |

## Arquivos

| Arquivo | Papel |
| :--- | :--- |
| `duckdb_server_startup.sh` | Encerra os servidores ativos e inicia `qk` e `im` |
| `duckdb_server_startup.sql` | Configuração de sessão de cada servidor, lida com `-init` |

No servidor, os dois ficam em `/opt/hpc/scripts/duckdb/`.

## Como funciona

1. `duckdb_server_startup.sh` carrega as variáveis de `duckdb_config.sh`, confere os
   caminhos e carrega o token `DUCKDB_QUACK_TOKEN` do arquivo de segredos.
1. Finaliza os servidores em execução e espera até 120 s que o `duckdb` feche a base
   nativa de forma limpa (checkpoint).
1. Inicia cada servidor em segundo plano com `duckdb -unsigned -init
   duckdb_server_startup.sql`, seguido de dois `-cmd`: o segredo do tipo `quack` com o
   token e o `quack_serve` na porta do servidor.
1. `duckdb_server_startup.sql` define threads, memória, temporários, otimizador,
   armazenamento, cache e as configurações do Quack, e carrega as extensões. Threads e
   memória vêm das variáveis de ambiente, lidas por `getenv`.
1. A entrada padrão de cada `duckdb` fica aberta por um `sleep infinity` renomeado
   (`duckdb_qk_keepalive` e `duckdb_im_keepalive`). Para encerrar um servidor, basta
   finalizar esse processo: o `duckdb` recebe fim de entrada e fecha a base.
1. Ao final, o script lista as portas em escuta e o fim dos logs.

Os servidores escutam só em `localhost`, sem TLS.

## Dependências fora do repositório

O `duckdb_server_startup.sh` faz `source` de `/opt/hpc/scripts/duckdb/duckdb_config.sh`,
que fica só no servidor e define:

| Variável | Conteúdo |
| :--- | :--- |
| `DUCKDB_BIN` | executável `duckdb` (`/opt/hpc/duckdb/latest/bin/duckdb`) |
| `DUCKDB_LOG` | pasta dos logs `qk.log` e `im.log` |
| `DUCKDB_SECRET` | arquivo com `DUCKDB_QUACK_TOKEN` (`/opt/hpc/oracle/secrets.env`) |
| `DUCKDB_THREADS_LIMIT` | threads de cada servidor |
| `DUCKDB_SERVER_STARTUP` | caminho do `duckdb_server_startup.sql` |
| `DUCKDB_QK_DATABASE` | arquivo da base nativa |
| `DUCKDB_QK_PORT`, `DUCKDB_IM_PORT` | portas dos servidores |
| `DUCKDB_QK_MEMORY_LIMIT`, `DUCKDB_IM_MEMORY_LIMIT` | memória de cada servidor, em percentual da RAM |

Também precisam existir no servidor:

1. O executável `duckdb` 2.0.1 e as extensões carregadas pelo SQL na pasta de
   `extension_directories` (`/opt/hpc/duckdb/latest/extensions`).
1. A variável `TMPDIR`, raiz dos temporários de cada processo.
1. `pkill`, `pgrep`, `ss` e `timeout`.

## Uso

Executar linha a linha no terminal bash, sem `sudo`, ou de uma vez:

```bash
bash /opt/hpc/scripts/duckdb/duckdb_server_startup.sh
```

O mesmo script reinicia os servidores. Para só encerrar:

```bash
pkill -f duckdb_qk_keepalive; pkill -f duckdb_im_keepalive
```

Um cliente se conecta com o mesmo token:

```sql
CREATE SECRET quack_local (TYPE quack, TOKEN '<token>');
ATTACH 'quack:localhost:9494' AS qk;
ATTACH 'quack:localhost:9696' AS im;
```

## Ambiente de teste

O contêiner `ludu` de `docker/compose.yaml` monta estes dois arquivos em
`/opt/hpc/scripts/duckdb/` e usa um `duckdb_config.sh` de teste
(`docker/quack/duckdb_config.sh`), com os mesmos caminhos e portas e recursos menores. A
entrada `docker/quack/iniciar_ludu.sh` grava o token, executa o startup, confere as portas
e, ao parar o contêiner, encerra os servidores.
