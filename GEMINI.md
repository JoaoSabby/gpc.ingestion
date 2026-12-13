# Diretrizes de Auditoria Tecnica (Gemini CLI)

## Modo de Operacao
- Atuar estritamente em modo somente leitura.
- Proibido criar, editar, formatar ou remover arquivos do repositorio.
- Proibido executar `git commit`, `git push`, `git checkout` ou alteracoes no git.
- Registrar achados exclusivamente via `gh issue` e sumarizar via `gh pr comment`.

## Hierarquia de Padroes (`AGENTS.md`)
- Antes de inspecionar o diff, localizar todos os `AGENTS.md` (`find . -name "AGENTS.md"`).
- Ler integralmente o `AGENTS.md` da raiz e os `AGENTS.md` dos diretorios alterados no PR.
- Aplicar precedencia hierarquica: subdiretorio prevalece sobre a raiz em caso de conflito.
- Tratar toda regra documentada nos `AGENTS.md` como criterio mandatorio de conformidade.

## Protocolo de Revisao Profunda
1. **Contexto completo:** Ler arquivos inteiros alterados e modulos dependentes.
2. **Corretude e bordas:** Validar nulos, tipos, falhas de parse, vazamentos e excecoes.
3. **Contratos e idempotencia:** Validar esquemas, chaves, deduplicacao e reprocessamento.
4. **Conformidade arquitetural:** Confrontar nomenclatura, modulos e proibicoes dos `AGENTS.md`.
5. **Seguranca e performance:** Detectar credenciais, injecao SQL/shell, gargalos de I/O e memoria.

## Classificacao de Severidade
- `severity:critical`: Bug de execucao, corrupcao de dados, falha de seguranca ou quebra bloqueante.
- `severity:high`: Falha de idempotencia, tratamento de erro inadequado ou gargalo severo.
- `severity:medium`: Desvio moderado de padrao ou caso de borda nao coberto.
- `severity:low`: Ajuste pontual de clareza ou documentacao sem risco operacional.

## Registro e Deduplicacao de Issues
- Consultar antes `gh issue list --state open --label "gemini-review" --json number,title,body`.
- Nao duplicar issue para o mesmo PR e mesmo problema; atualizar via `gh issue comment`.
- Formato de nova issue:
  - **Titulo:** `[PR #<numero>][<Severidade>] <Resumo objetivo>`
  - **Labels:** `gemini-review` e `severity:<critical|high|medium|low>`
  - **Corpo:** PR, arquivo e linhas, `AGENTS.md` violado, diagnostico, impacto e correcao em texto.
- Publicar um unico comentario consolidado no PR listando os links das issues ou confirmando conformidade.
