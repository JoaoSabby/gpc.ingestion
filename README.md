# gpc.ingestion

Carga mensal de arquivos TXT (DBC) e de tabelas de referência (appendix) no Oracle, schema `BDQ`, com DuckDB como camada intermediária.

O plano de produção está em [plano_producao.md](plano_producao.md). Ele é a referência para todas as decisões de arquitetura, nomes, tabelas e testes.

## Pré-requisitos

**Software**

| Item | Versão | Observação |
| --- | --- | --- |
| R | versão corporativa padrão | sem configuração de usuário (`.Renviron` e `.Rprofile` só no nível corporativo) |
| Pacotes R | `targets`, `autometric`, `duckdb`, `DBI`, `digest`, `yaml` | binários do repositório corporativo |
| DuckDB | 2.0.1 | instalação padrão |
| Extensões DuckDB | `oracle` (cofin), `oraduck`, `zipfs`, `encodings`, `excel`, `json` | pelos repositórios oficiais, sem compilar |
| Oracle | 19.32 EE (produção) | teste: `gvenzl/oracle-free`, versão mais recente |
| Docker | qualquer versão atual | somente para o ambiente de teste |

**Acesso**

- Usuário de teste criado no container Oracle de teste.
- No servidor de produção: acesso ao schema `BDQ` e às pastas `/soft/bdq/data/`, `/soft/bdq/link/` e `/soft/bdq/backup/`.

## Estrutura

```text
gpc.ingestion/
├── README.md              # este arquivo
├── plano_producao.md      # plano de produção (referência)
├── cadastro/              # um YAML por tabela (criado na implementação)
├── Funcoes/               # funções exclusivas do ingestion (criado na implementação)
└── tests/                 # dados fictícios e DDL das tabelas TST_* (criado na implementação)
```

As pastas `cadastro/`, `Funcoes/` e `tests/` são criadas quando o código começar. Até lá, o repositório contém só a documentação e o setup.

## Execução de testes

Os testes do plano só rodam por solicitação explícita do responsável. Nenhum teste ou verificação do Passo 0 roda automaticamente.

## Ordem de preparação

1. Instalar R e os pacotes da tabela de pré-requisitos.
2. Instalar DuckDB 2.0.1 e as extensões pelos repositórios oficiais.
3. Subir o container Oracle de teste e criar o usuário de teste.
4. Confirmar, no ambiente de teste, os itens do Passo 0 do plano (seção 13).
5. Só depois disso, iniciar a implementação.
