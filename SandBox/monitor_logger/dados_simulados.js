// Prototipo: dados simulados no formato do /status, com as linhas do pipeline.log de cada unidade
(function(){
  "use strict";

  const steps = [
    ["Verification", "Checking", "sourceZip", "CheckSourceZip"],
    ["Verification", "Checking", "sourceZipHash", "CheckSourceZipHash"],
    ["Verification", "Checking", "targetTable", "CheckTableOracle"],
    ["Extraction", "Setting up", "workSchema", "CreateWorkSchema"],
    ["Extraction", "Extracting", "sourceDataFile", "ExtractSourceDataFile"],
    ["Extraction", "Extracting", "sourceLayoutFile", "ExtractSourceLayoutFile"],
    ["Extraction", "Registering", "ingestManifest", "CreateManifest"],
    ["Extraction", "Loading", "tableStructure", "ReadTableStructureOracle"],
    ["Extraction", "Loading", "sourceDataLayout", "LoadSourceDataLayout"],
    ["Extraction", "Loading", "sourceTable", "LoadSourceData"],
    ["Preparation", "Validating", "validatedTable", "ValidateTableBatch"],
    ["Preparation", "Enriching", "enrichedTable", "EnrichTable"],
    ["Integration", "Staging", "stageTable", "CopyTableStageOracle"],
    ["Integration", "Staging", "stageExceptions", "ValidateTableStageOracle"],
    ["Integration", "Publishing", "auditTable", "PublishAudit"],
    ["Integration", "Publishing", "profileColumn", "PublishProfile"],
    ["Integration", "Inserting", "insertedTable", "InsertTableOracle"],
    ["Integration", "Reconciling", "reconciledTable", "ReconcileTableOracle"],
    ["Integration", "Sealing", "sealedTable", "SealTableOracle"],
    ["Integration", "Sealing", "tableStats", "GatherTableStatsOracle"],
    ["Conclusion", "Publishing", "concludedManifest", "PublishManifest"],
    ["Conclusion", "Cleaning", "workTables", "DropWorkTables"]
  ].map(([PHASE, STAGE, STEP, STEP_FUNCTION]) => ({PHASE, STAGE, STEP, STEP_FUNCTION}));

  // Blocos (##) e SQL de cada no; ROWS so nas linhas de SQL
  function script(t){
    const T = t.name, c = t.code, ym = t.ym, rows = t.rows, valid = t.valid, rej = rows - valid;
    return {
      CheckSourceZip: [
        "Identifica a tabela e o mes da carga em andamento",
        "Confere a existencia do ZIP de origem",
        "Confere os arquivos de dados e de layout da tabela dentro do ZIP"],
      CheckSourceZipHash: [
        "Calcula o hash SHA-256 do ZIP inteiro, sem descompactar",
        "Confere que o ZIP nao foi entregue em outro mes da tabela",
        {SQL: `SELECT COUNT(*) AS N FROM ora.BDQ.DI_INGEST_MANIFEST WHERE TABLE_CODE = '${c}' AND ZIP_SHA256 = 'a91f0c3e…' AND DATA_REFERENCIA <> DATE '${ym}-01'`, ROWS: 1},
        "Registra o hash conferido no log do pipeline"],
      CheckTableOracle: [
        "Confere a existencia da tabela de destino no esquema BDQ",
        {SQL: `SELECT TABLE_NAME FROM ora.SYS.ALL_TABLES WHERE OWNER = 'BDQ' AND TABLE_NAME = '${T}'`, ROWS: 1},
        "Registra a tabela conferida no log do pipeline"],
      CreateWorkSchema: [
        "Cria o schema das tabelas de trabalho no motor de processamento",
        {SQL: "CREATE SCHEMA IF NOT EXISTS dk.INGESTION", ROWS: 0},
        "Registra o schema no log do pipeline"],
      ExtractSourceDataFile: [
        "Prepara a pasta de extracao no store do pipeline",
        "Extrai do ZIP o arquivo de dados da tabela",
        "Descreve o arquivo extraido, para o manifesto"],
      ExtractSourceLayoutFile: [
        "Extrai do ZIP o arquivo de layout da tabela"],
      CreateManifest: [
        "Monta a chave da entrega",
        "Define a fase inicial: arquivo igual ao da ultima entrega conclui sem carga",
        "Registra a entrega da tabela no mes, sem contagens",
        {SQL: `BEGIN\n  INSERT INTO BDQ.DI_INGEST_MANIFEST (ID_DI_INGEST_MANIFEST, TABLE_CODE, DATA_REFERENCIA, LOAD_MODE, PHASE, FILE_SHA256)\n  VALUES ('01a27602-a650-7771-b63e-d15fe9951793', '${c}', DATE '${ym}-01', 'APPEND', 'EXTRACTED', '3de5dfcb…');\n  COMMIT;\nEND;`, ROWS: 1}],
      ReadTableStructureOracle: [
        "Le do dicionario do Oracle a estrutura da tabela de destino",
        {SQL: `SELECT COLUMN_NAME, DATA_TYPE, DATA_LENGTH, DATA_PRECISION, DATA_SCALE, NULLABLE FROM ora.SYS.ALL_TAB_COLUMNS WHERE OWNER = 'BDQ' AND TABLE_NAME = '${T}' ORDER BY COLUMN_ID`, ROWS: t.cols},
        "Reune a estrutura da tabela de destino"],
      LoadSourceDataLayout: [
        "Le as colunas do layout e o total de registros do rodape, ja tratados pelo DuckDB",
        {SQL: `SELECT * FROM read_csv('/soft/bdq/store/${c}/${ym.replace("-", "")}01/extracted_txt/${c}_${ym.replace("-", "")}01_layout.txt', delim = ';', header = true, all_varchar = true)`, ROWS: t.cols},
        "Valida quantidade, repeticao e formato dos nomes",
        "Valida o tipo de cada coluna pela tabela de tipos do layout",
        "Valida o total de registros do rodape"],
      LoadSourceData: [
        "Preserva a ordem do arquivo na leitura, base da numeracao das linhas",
        "Define os nomes da carga",
        "Monta o valor tipado de cada coluna",
        "Monta os apontamentos de cada coluna",
        {SQL: `CREATE OR REPLACE TABLE dk.INGESTION.${T} AS\nSELECT LINE_NUMBER, LINE_TEXT,\n       TRY_CAST(NUM_CONTA AS DECIMAL(12,0)) AS NUM_CONTA,\n       upper(strip_accents(trim(NOME_TITULAR))) AS NOME_TITULAR,\n       TRY_STRPTIME(DT_ABERTURA, '%Y%m%d')::DATE AS DT_ABERTURA,\n       TRY_CAST(replace(VL_LIMITE, ',', '.') AS DECIMAL(15,2)) AS VL_LIMITE,\n       DATE '${ym}-01' AS DATA_REFERENCIA,\n       list_concat(\n         CASE WHEN len(string_split(LINE_TEXT, ';')) <> ${t.cols} THEN [{'RULE': 'FIELD_COUNT', 'COLUMN_NAME': NULL, 'OBSERVED_VALUE': NULL, 'CONSTRAINT_NAME': NULL}] ELSE [] END,\n         CASE WHEN NUM_CONTA IS NOT NULL AND TRY_CAST(NUM_CONTA AS DECIMAL(12,0)) IS NULL THEN [{'RULE': 'CONVERSION', 'COLUMN_NAME': 'NUM_CONTA', 'OBSERVED_VALUE': NUM_CONTA, 'CONSTRAINT_NAME': NULL}] ELSE [] END,\n         CASE WHEN contains(LINE_TEXT, '\uFFFD') THEN [{'RULE': 'ENCODING', 'COLUMN_NAME': NULL, 'OBSERVED_VALUE': NULL, 'CONSTRAINT_NAME': NULL}] ELSE [] END\n       ) AS FINDINGS\n  FROM dk.INGESTION.${T}_TXT -- leitura do TXT com LINE_NUMBER\n ORDER BY LINE_NUMBER`, ROWS: rows}],
      ValidateTableBatch: [
        "Confere que o arquivo nao traz coluna ausente na tabela de destino",
        "Aponta as linhas sem outro apontamento que repetem a chave unica da tabela",
        {SQL: `CREATE OR REPLACE TABLE dk.INGESTION.${T} AS SELECT t.* REPLACE (list_concat(FINDINGS, …) AS FINDINGS) FROM dk.INGESTION.${T} t`, ROWS: rows},
        "Registra a validacao do arquivo no log do pipeline"],
      EnrichTable: [
        "Define a tabela enriquecida: a propria tabela validada, quando nao ha enriquecimento"],
      CopyTableStageOracle: [
        "Confere que a tabela de trabalho tem todas as colunas da tabela oficial",
        "Recria a _STAGE vazia por CTAS, sem indices, em NOLOGGING e aceitando nulo",
        {SQL: `CREATE TABLE BDQ.${T}_STAGE ORGANIZATION HEAP NOLOGGING ROW STORE COMPRESS ADVANCED AS SELECT … FROM BDQ.${T} WHERE 1 = 0`, ROWS: 0},
        "Monta as constraints da _STAGE: nulidade, tamanho, precisao e CHECKs da oficial",
        "Copia para a _STAGE as linhas sem apontamento, em direct path",
        {SQL: `COPY (SELECT * EXCLUDE (LINE_TEXT, FINDINGS) FROM dk.INGESTION.${T} WHERE len(FINDINGS) = 0)\n  TO 'BDQ.${T}_STAGE' (FORMAT ORADUCK, CONNECTION 'ora_bulk')`, ROWS: t.staged},
        "Confere as linhas copiadas com as linhas sem apontamento"],
      ValidateTableStageOracle: [
        "Valida as constraints da _STAGE e registra as linhas que as violam",
        {SQL: `ALTER TABLE BDQ.${T}_STAGE ENABLE VALIDATE CONSTRAINT CK_${T}_STAGE_007 EXCEPTIONS INTO BDQ.DI_EXCEPTION_STAGE`, ROWS: 0},
        "Acrescenta, nas linhas da tabela de trabalho, os apontamentos das excecoes da _STAGE",
        "Conta as linhas da _STAGE reprovadas pelas constraints",
        "Registra as excecoes no log do pipeline"],
      PublishAudit: [
        "Grava as pendencias de auditoria: uma linha por linha do arquivo com apontamento",
        {SQL: `INSERT INTO ora.BDQ.DI_INGEST_AUDIT SELECT … FROM dk.INGESTION.${T} WHERE len(FINDINGS) > 0`, ROWS: rej},
        "Conta as linhas lidas, validas e rejeitadas da entrega",
        "Confere a auditoria gravada"],
      PublishProfile: [
        "Define o tipo de perfil de cada coluna pela familia do tipo Oracle",
        "Calcula as estatisticas de todas as colunas em uma leitura das linhas sem apontamento",
        {SQL: `SELECT COUNT(*), COUNT(NUM_CONTA), approx_count_distinct(NUM_CONTA), min(NUM_CONTA), max(NUM_CONTA), … FROM dk.INGESTION.${T} WHERE len(FINDINGS) = 0`, ROWS: t.cols},
        "Calcula moda, mais frequentes e, nas categorias, entropia e distribuicao das colunas",
        {SQL: `INSERT INTO ora.BDQ.DQ_PROFILE_COLUMN SELECT … FROM dk.INGESTION.${T}_PROFILE`, ROWS: t.cols}],
      InsertTableOracle: [
        "Define a particao de destino: a do mes no APPEND e a unica P_ALL no MERGE",
        "Define o limite de linhas rejeitadas e o percentual da entrega",
        "Monta as listas de colunas da carga",
        "APPEND: insere as linhas da _STAGE em uma unica transacao, com limite, ERR$ e manifesto",
        {SQL: `BEGIN\n  UPDATE BDQ.DI_INGEST_MANIFEST SET PHASE = 'VALIDATED', ROWS_READ = ${rows}, ROWS_VALID = ${valid}, ROWS_REJECTED = ${rej} WHERE ID_DI_INGEST_MANIFEST = '01a27602-…';\n  COMMIT;\n  IF v_rejected_pct > 2 THEN RAISE_APPLICATION_ERROR(-20010, '…'); END IF;\n  ALTER TABLE BDQ.${T} MODIFY PARTITION FOR (DATE '${ym}-01') READ WRITE;\n  INSERT /*+ APPEND ENABLE_PARALLEL_DML PARALLEL */ INTO BDQ.${T} PARTITION FOR (DATE '${ym}-01')\n  SELECT … FROM BDQ.${T}_STAGE\n  LOG ERRORS INTO BDQ.ERR$_${T} REJECT LIMIT UNLIMITED;\n  …\nEND;`, ROWS: valid},
        "Registra a carga no log do pipeline"],
      ReconcileTableOracle: [
        "Le as linhas carregadas registradas no manifesto pela mesma transacao da carga",
        {SQL: `SELECT COUNT(*) AS N FROM ora.BDQ.${T} PARTITION FOR (DATE '${ym}-01')`, ROWS: valid},
        "R3: no APPEND, carregadas = validas = linhas da particao do mes"],
      SealTableOracle: [
        "Nomeia a particao e a fecha para escrita",
        {SQL: `ALTER TABLE BDQ.${T} MODIFY PARTITION FOR (DATE '${ym}-01') READ ONLY`, ROWS: 0}],
      GatherTableStatsOracle: [
        "Coleta as estatisticas do otimizador da particao selada",
        {SQL: `BEGIN DBMS_STATS.GATHER_TABLE_STATS(ownname => 'BDQ', tabname => '${T}', partname => 'P_${ym.replace("-", "")}', granularity => 'PARTITION'); END;`, ROWS: 0}],
      PublishManifest: [
        "Conclui a entrega: a carga foi selada, tem estatisticas e perfil gravado",
        {SQL: `UPDATE BDQ.DI_INGEST_MANIFEST SET PHASE = 'CONCLUDED' WHERE ID_DI_INGEST_MANIFEST = '01a27602-…'`, ROWS: 1},
        "Confere a conclusao gravada",
        "Registra a entrega concluida no log do pipeline"],
      DropWorkTables: [
        "Remove a pasta dos TXT extraidos do ZIP",
        "Remove o schema de trabalho do motor de processamento, com todas as suas tabelas",
        {SQL: "DROP SCHEMA IF EXISTS dk.INGESTION CASCADE", ROWS: 0},
        "Remove a _STAGE da tabela no Oracle",
        {SQL: `DROP TABLE BDQ.${T}_STAGE PURGE`, ROWS: 0}]
    };
  }

  // Nos que o crew roda juntos (intercalam linhas no log)
  const parallel = [["sourceDataFile", "sourceLayoutFile"], ["tableStructure", "sourceDataLayout"], ["auditTable", "profileColumn"]];

  // Monta as linhas do log ate um passo; stopAt = indice do passo em execucao ou com erro
  function buildLog(t, stopAt, mode){
    const sc = script(t);
    const start = new Date(t.start);
    let clock = start.getTime();
    const out = [];
    const emit = (step, item) => {
      clock += 120 + ((item.SQL ? 2600 : 380) * (1 + (out.length * 7) % 5) / 3);
      const base = {LOG_TIME: new Date(clock).toISOString().replace("T", " ").replace("Z", ""),
        LOG_LEVEL: "INFO", PROCESS: "IngestCurrent", PHASE: step.PHASE, STAGE: step.STAGE, OPERATION: step.STEP_FUNCTION};
      out.push(typeof item === "string" ? {...base, BLOCK: item} : {...base, BLOCK: null, ...item});
    };
    const done = new Set();
    steps.forEach((step, k) => {
      if(k > stopAt || done.has(step.STEP)) return;
      const group = parallel.find((g) => g.includes(step.STEP));
      const members = group ? steps.filter((s) => group.includes(s.STEP)) : [step];
      members.forEach((m) => done.add(m.STEP));
      const lists = members.map((m) => {
        let items = sc[m.STEP_FUNCTION].slice();
        if(mode === "running" && k === stopAt) items = items.slice(0, m.STEP_FUNCTION === "PublishAudit" ? 3 : 3);
        if(mode === "error" && k === stopAt) items = items.slice(0, 4);
        return items;
      });
      const n = Math.max(...lists.map((l) => l.length));
      for(let i = 0; i < n; i += 1) lists.forEach((l, j) => { if(l[i]) emit(members[j], l[i]); });
    });
    if(mode === "error"){
      const step = steps[stopAt];
      clock += 4200;
      out.push({LOG_TIME: new Date(clock).toISOString().replace("T", " ").replace("Z", ""), LOG_LEVEL: "ERROR",
        PROCESS: "IngestCurrent", PHASE: step.PHASE, STAGE: step.STAGE, OPERATION: step.STEP_FUNCTION,
        ERROR_MESSAGE: `Linhas rejeitadas acima do limite: 3.912 de 96.410 (4,06%), limite de 2%. A carga de ${t.name} em ${t.ym} foi desfeita com ROLLBACK.\nORA-20010: rejected rows above max_rejected_pct\nORA-06512: at line 14`});
    }
    return {lines: out, elapsed: (clock - start.getTime()) / 1000};
  }

  const tables = {
    tstv01: {code: "tstv01", name: "TST_CONTA", ym: "2026-12", rows: 184233, valid: 183990, staged: 184002, cols: 24, start: "2026-12-14T22:31:04.120Z"},
    tstv02: {code: "tstv02", name: "TST_CLIENTE", ym: "2026-12", rows: 96410, valid: 92498, staged: 92611, cols: 31, start: "2026-12-14T22:35:52.400Z"},
    tstv03: {code: "tstv03", name: "TST_OPERACAO", ym: "2026-12", rows: 1284552, valid: 1284419, staged: 1284419, cols: 42, start: "2026-12-14T22:43:10.000Z"},
    tstv04: {code: "tstv04", name: "TST_GARANTIA", ym: "2026-12", rows: 51207, valid: 51207, staged: 51207, cols: 18, start: "2026-12-14T22:47:30.000Z"}
  };
  const last = steps.length - 1;
  const idx = (name) => steps.findIndex((s) => s.STEP === name);

  // Uma unidade no formato do /status, com o log
  function unit(code, status, stopAt){
    const t = tables[code];
    const states = {};
    steps.forEach((s, k) => {
      states[s.STEP] = status === "waiting" || status === "skipped" ? "waiting"
        : status === "done" || k < stopAt ? "completed"
        : k === stopAt ? (status === "error" ? "errored" : "dispatched") : "waiting";
    });
    let log = {lines: [], elapsed: 0}, runningNodes = 0;
    if(status === "running"){
      const group = parallel.find((g) => g.includes(steps[stopAt].STEP)) || [steps[stopAt].STEP];
      group.forEach((g) => { states[g] = "dispatched"; });
      runningNodes = group.length;
      log = buildLog(t, Math.max(...group.map(idx)), "running");
    }
    if(status === "error") log = buildLog(t, stopAt, "error");
    if(status === "done") log = buildLog(t, last, "done");
    return {label: code, detail: `${t.ym}-01`, status, steps: states, elapsed: log.elapsed,
      log: log.lines, runningNodes, skipReason: "entrega já concluída",
      logFile: `/soft/bdq/store/${code}/${t.ym.replace("-", "")}01/logger/pipeline.log`};
  }

  window.buildScenario = function(name){
    let units;
    if(name === "execucao"){
      units = [unit("tstv01", "done"), unit("tstv02", "running", idx("auditTable")), unit("tstv03", "waiting"), unit("tstv04", "waiting")];
    } else if(name === "erro"){
      units = [unit("tstv01", "done"), unit("tstv02", "error", idx("insertedTable")), unit("tstv03", "done"), unit("tstv04", "skipped")];
    } else {
      units = [unit("tstv01", "done"), unit("tstv02", "done"), unit("tstv03", "skipped"), unit("tstv04", "done")];
    }
    return {title: "IngestCurrent", unitTitle: "Pipelines", steps, units};
  };
})();

// Cenario extremo: muitas fases e uma fase com muitas operacoes
(function(){
  "use strict";
  const verbs = ["Read", "Check", "Build", "Compute", "Write", "Merge", "Score", "Publish", "Validate", "Transform"];
  const objects = ["Customer", "Account", "Contract", "Payment", "Collateral", "Rating", "Exposure", "Segment", "Feature", "Model", "Limit", "Default"];
  const plan = [
    ["Acquisition", ["Fetching", "Registering"], 4], ["Verification", ["Checking"], 3],
    ["Extraction", ["Extracting", "Loading"], 6], ["Parsing", ["Parsing"], 3],
    ["Typing", ["Casting"], 2], ["Validation", ["Validating", "Deduplicating"], 5],
    ["FeatureEngineering", ["Joining", "Aggregating", "Windowing", "Encoding", "Imputing", "Scaling", "Selecting"], 34],
    ["Training", ["Splitting", "Fitting", "Tuning"], 7], ["Scoring", ["Scoring"], 4],
    ["Integration", ["Staging", "Inserting", "Sealing"], 6], ["Reporting", ["Publishing"], 3],
    ["Conclusion", ["Publishing", "Cleaning"], 3]
  ];
  const steps = [];
  plan.forEach(([phase, stages, n], p) => {
    for(let k = 0; k < n; k += 1){
      const stage = stages[Math.floor(k * stages.length / n)];
      const fn = verbs[(p + k) % verbs.length] + objects[(p * 7 + k * 5) % objects.length] + (k > 11 ? "Window" + (k % 6) : "");
      const name = fn + (steps.some((s) => s.STEP_FUNCTION === fn) ? "Step" + k : "");
      steps.push({PHASE: phase, STAGE: stage, STEP: name.charAt(0).toLowerCase() + name.slice(1) + "Table", STEP_FUNCTION: name});
    }
  });
  const runAt = steps.findIndex((s) => s.PHASE === "FeatureEngineering") + 21;
  const start = Date.parse("2026-12-15T00:30:00Z");
  let clock = start;
  const log = [];
  const states = {};
  steps.forEach((s, k) => {
    const running = k >= runAt && k < runAt + 4;
    states[s.STEP] = k === 1 || k === 2 ? "skipped" : k < runAt ? "completed" : running ? "dispatched" : "waiting";
    if(k >= runAt + 4) return;
    const blocks = ["Le as entradas da operacao", "Calcula o resultado da operacao", "Grava o resultado no store"];
    blocks.slice(0, running ? 2 : 3).forEach((b, j) => {
      clock += 400 + ((k * 13 + j * 7) % 9) * 450;
      const base = {LOG_TIME: new Date(clock).toISOString().replace("T", " ").replace("Z", ""), LOG_LEVEL: "INFO", PROCESS: "TrainModel", PHASE: s.PHASE, STAGE: s.STAGE, OPERATION: s.STEP_FUNCTION};
      log.push(j === 1 ? {...base, BLOCK: null, SQL: `SELECT * FROM dk.FEATURES.${s.STEP_FUNCTION.toUpperCase()}`, ROWS: 1000 + k * 377} : {...base, BLOCK: b});
    });
    if(running) clock -= 2600;
  });
  window.buildExtreme = () => ({title: "TrainModel", unitTitle: "Pipelines", steps, units: [{
    label: "credit_risk", detail: "2026-12-15", status: "running", steps: states, elapsed: (clock - start) / 1000 + 4,
    log, logFile: "/soft/bdq/store/credit_risk/20261215/logger/pipeline.log"}]});
})();

// Dependencias entre operacoes (arestas do tar_network), pelo nome do target
(function(){
  "use strict";
  const deps = {
    sourceZipHash: ["sourceZip"], targetTable: ["sourceZip"],
    workSchema: ["sourceZip", "sourceZipHash", "targetTable"],
    sourceDataFile: ["workSchema"], ingestManifest: ["workSchema", "sourceDataFile"],
    sourceLayoutFile: ["ingestManifest"], sourceDataLayout: ["sourceLayoutFile"], tableStructure: ["targetTable"],
    sourceTable: ["ingestManifest", "sourceDataFile", "sourceDataLayout", "tableStructure"],
    validatedTable: ["sourceTable", "tableStructure"], enrichedTable: ["validatedTable"],
    stageTable: ["enrichedTable", "tableStructure"], stageExceptions: ["stageTable"],
    auditTable: ["stageExceptions"], profileColumn: ["stageExceptions", "tableStructure"],
    insertedTable: ["auditTable", "tableStructure"], reconciledTable: ["insertedTable"],
    sealedTable: ["reconciledTable"], tableStats: ["sealedTable"],
    concludedManifest: ["tableStats", "profileColumn"], workTables: ["concludedManifest"]
  };
  const base = window.buildScenario;
  window.buildScenario = (name) => {
    const d = base(name);
    d.steps.forEach((s) => { s.DEPENDS = deps[s.STEP] || []; });
    return d;
  };
  const extreme = window.buildExtreme;
  window.buildExtreme = () => {
    const d = extreme();
    d.steps.forEach((s, k) => {
      const prev = d.steps[k - 1];
      s.DEPENDS = !prev ? [] : prev.STAGE === s.STAGE && prev.PHASE === s.PHASE && k % 3 ? [d.steps.find((x) => x.PHASE === s.PHASE && x.STAGE === s.STAGE).STEP] : [prev.STEP];
    });
    return d;
  };
})();

// Plano do monitor: JSON gravado pelo primeiro no em <store>/logger/monitor_plan.json.
// Descreve onde e como ler cada fonte; o monitor so segue o plano, sem conhecer o pipeline.
(function(){
  "use strict";
  function plan(d, u){
    return {
      PLAN_VERSION: 1,
      PROCESS: d.title,
      PIPELINE: u.label,
      DETAIL: u.detail,
      STORE: u.logFile.replace("/logger/pipeline.log", ""),
      HOST: {NAME: "ludu", PHYSICAL_CORES: 48, THREADS: 96, NUMA_NODES: 2, MEMORY_GB: 1400},
      WORKERS: 4,
      SERVICES: [
        {NAME: "Oracle", VERSION: "19.32 EE", KIND: "db", STATE: "ativo"},
        {NAME: "DuckDB", VERSION: "2.0.1", KIND: "engine", STATE: "ativo"},
        {NAME: "Valkey", VERSION: "9.2.2", KIND: "kv", STATE: "ativo"}
      ],
      SOURCES: {
        PROGRESS: {READER: "targets::tar_progress", FIELDS: {STEP: "name", STATE: "progress"}, USE: "estado de cada card"},
        NETWORK: {READER: "targets::tar_network", FIELDS: {FROM: "from", TO: "to"}, USE: "dependências ao focar um card"},
        META: {READER: "targets::tar_meta", FIELDS: {STEP: "name", SECONDS: "seconds", ERROR: "error"}, USE: "tempo e erro de quem já terminou"},
        LOGGER: {PATH: "logger/pipeline.log", FORMAT: "jsonl", FIELDS: {TIME: "LOG_TIME", LEVEL: "LOG_LEVEL", OPERATION: "OPERATION", BLOCK: "BLOCK", SQL: "SQL", ROWS: "ROWS", ERROR: "ERROR_MESSAGE"}, USE: "motivo do card, linhas no SQL e caixa de log"},
        CPU_CORES: {PATH: "/proc/stat", READER: "servidor do monitor (R)", INTERVAL_SECONDS: 1, FIELDS: {CPU: "cpuN", CORE: "core id (/proc/cpuinfo)", NODE: "physical id"}, USE: "barras por núcleo físico, como no htop"},
        TELEMETRY: {PATH: "telemetry/<STEP>.log", READER: "autometric::log_read", INTERVAL_SECONDS: 1, FIELDS: {TIME: "time", CPU: "core", MEMORY_MB: "rss"}, USE: "CPU e memória por card e da máquina"}
      },
      STEPS: d.steps.map((s) => ({STEP: s.STEP, OPERATION: s.STEP_FUNCTION, PHASE: s.PHASE, STAGE: s.STAGE, DEPENDS: s.DEPENDS}))
    };
  }

  // Telemetria simulada de uma operacao, uma amostra por segundo (core em % de um nucleo, rss em MB)
  window.simTelemetry = function(operation, seconds){
    let h = 0;
    for(const c of operation) h = (h * 31 + c.charCodeAt(0)) % 9973;
    const heavy = /^(Load|Validate|Publish|Compute|Transform|Build|Score)/.test(operation) && !/Oracle$/.test(operation);
    const coreTop = heavy ? 900 + (h % 1400) : 40 + (h % 90);
    const rssTop = heavy ? 2200 + (h % 4200) : 380 + (h % 520);
    const n = Math.max(1, Math.round(seconds));
    return Array.from({length: n}, (_, k) => {
      const ramp = Math.min(1, (k + 1) / Math.max(2, n * 0.35));
      const wave = 0.78 + 0.22 * Math.sin((k + h) * 0.9);
      return {time: k, core: Math.round(coreTop * ramp * wave), rss: Math.round(380 + (rssTop - 380) * ramp * (0.94 + 0.06 * Math.cos(k + h)))};
    });
  };

  const scenario = window.buildScenario, extreme = window.buildExtreme;
  const withPlan = (d) => { d.units.forEach((u) => { u.plan = plan(d, u); }); return d; };
  window.buildScenario = (name) => withPlan(scenario(name));
  window.buildExtreme = () => withPlan(extreme());
})();

// Cenario #repetido: MERGE com o mesmo FILE_SHA256 da ultima entrega concluida.
// CreateManifest conclui o manifesto e cancela o no (tar_cancel); os seguintes ficam cancelados.
(function(){
  "use strict";
  const base = window.buildScenario;
  window.buildScenario = (name) => {
    if(name !== "repetido") return base(name);
    const d = base("concluido");
    const u = d.units.find((x) => x.label === "tstv04");
    const cut = d.steps.findIndex((s) => s.STEP === "ingestManifest");
    d.steps.forEach((s, k) => { u.steps[s.STEP] = k < cut ? "completed" : "canceled"; });
    const keep = new Set(d.steps.slice(0, cut).map((s) => s.STEP_FUNCTION));
    const lines = u.log.filter((r) => keep.has(r.OPERATION));
    const last = Date.parse(lines.at(-1).LOG_TIME.replace(" ", "T") + "Z");
    const stamp = (ms) => new Date(ms).toISOString().replace("T", " ").replace("Z", "");
    const ctx = {LOG_LEVEL: "INFO", PROCESS: "IngestCurrent", PHASE: "Extraction", STAGE: "Registering", OPERATION: "CreateManifest"};
    lines.push({...ctx, LOG_TIME: stamp(last + 400), BLOCK: "Monta a chave da entrega"});
    lines.push({...ctx, LOG_TIME: stamp(last + 900), BLOCK: "Arquivo igual ao da ultima entrega concluida: conclui sem carga"});
    lines.push({...ctx, LOG_TIME: stamp(last + 2300), BLOCK: null, SQL: "BEGIN\n  INSERT INTO BDQ.DI_INGEST_MANIFEST (ID_DI_INGEST_MANIFEST, TABLE_CODE, DATA_REFERENCIA, LOAD_MODE, PHASE, FILE_SHA256, ID_DI_INGEST_MANIFEST_ORIGINAL)\n  VALUES ('01a2…', 'tstv04', DATE '2026-12-01', 'MERGE', 'CONCLUDED', '3de5dfcb…', '0193…');\n  COMMIT;\nEND;", ROWS: 1});
    lines.push({...ctx, LOG_TIME: stamp(last + 2700), BLOCK: "Apaga os TXT extraidos e o schema de trabalho e cancela o no"});
    u.log = lines;
    u.elapsed = (last + 2700 - Date.parse(lines[0].LOG_TIME.replace(" ", "T") + "Z")) / 1000 + 1;
    u.cancelReason = "arquivo repetido: mesmo FILE_SHA256 da última entrega concluída";
    d.units = [u];
    return d;
  };
})();
