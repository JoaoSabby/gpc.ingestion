// Grafico UpSet desenhado com Observable Plot e d3 (embutidos na pagina).
// Recebe as intersecoes ja agregadas pelo R e monta tres paineis alinhados:
// barras de intersecao, matriz de pertinencia e barras de tamanho dos conjuntos.
(function(){
  "use strict";

  // Formatos numericos e textos fixos
  const formatInteger = new Intl.NumberFormat("pt-BR", {maximumFractionDigits: 0});
  const formatCompact = new Intl.NumberFormat("pt-BR", {notation: "compact", maximumFractionDigits: 1});
  const formatPercent = new Intl.NumberFormat("pt-BR", {style: "percent", maximumFractionDigits: 1});
  const sortLabels = {count: "Tamanho", degree: "Grau", sets: "Conjuntos"};

  // Largura do texto para reservar a coluna dos nomes dos conjuntos
  function measureText(textValues, font){
    const context = document.createElement("canvas").getContext("2d");
    context.font = font;
    return d3.max(textValues, (textValue) => context.measureText(textValue).width) || 0;
  }

  // Ordena as intersecoes pelo criterio escolhido, com desempate estavel
  function sortIntersections(intersections, sortKey, setOrder){
    const sortedIntersections = intersections.slice();
    const byCount = (a, b) => d3.descending(a.count, b.count);
    const byDegree = (a, b) => d3.ascending(a.degree, b.degree);
    const bySets = (a, b) => d3.ascending(
      d3.min(a.sets, (s) => setOrder.get(s)),
      d3.min(b.sets, (s) => setOrder.get(s))
    );
    const comparators = {
      count: [byCount, byDegree],
      degree: [byDegree, byCount],
      sets: [bySets, byDegree, byCount]
    }[sortKey];
    return sortedIntersections.sort((a, b) => {
      for(const comparator of comparators){
        const comparison = comparator(a, b);
        if(comparison !== 0) return comparison;
      }
      return d3.ascending(a.key, b.key);
    });
  }

  // Texto da dica de uma intersecao
  function describeIntersection(intersection, spec){
    const setNames = intersection.sets.map((s) => `<b>${escapeHtml(s)}</b>`).join(" + ");
    const onlyText = intersection.degree === 1 ? "somente" : "exatamente";
    return `<div class="upset-tip-title">${onlyText} ${setNames}</div>` +
      `<div class="upset-tip-row"><span>${escapeHtml(spec.countLabel)}</span>` +
      `<b>${formatInteger.format(intersection.count)}</b></div>` +
      `<div class="upset-tip-row"><span>Participação</span>` +
      `<b>${formatPercent.format(intersection.count / spec.total)}</b></div>` +
      `<div class="upset-tip-row"><span>Grau</span><b>${intersection.degree}</b></div>`;
  }

  // Texto da dica de um conjunto
  function describeSet(set, spec, intersections){
    const intersectionCount = intersections.filter((i) => i.sets.includes(set.name)).length;
    return `<div class="upset-tip-title"><b>${escapeHtml(set.name)}</b></div>` +
      `<div class="upset-tip-row"><span>${escapeHtml(spec.countLabel)}</span>` +
      `<b>${formatInteger.format(set.size)}</b></div>` +
      `<div class="upset-tip-row"><span>Participação</span>` +
      `<b>${formatPercent.format(set.size / spec.total)}</b></div>` +
      `<div class="upset-tip-row"><span>Combinações</span><b>${intersectionCount}</b></div>`;
  }

  // Escapa texto vindo dos dados antes de entrar em HTML
  function escapeHtml(textValue){
    return String(textValue).replace(/[&<>"']/g, (c) => ({
      "&": "&amp;", "<": "&lt;", ">": "&gt;", "\"": "&quot;", "'": "&#39;"
    })[c]);
  }

  // Desenha os tres paineis para a largura disponivel
  function drawPanels(root, spec, state){
    const availableWidth = root.clientWidth;
    if(availableWidth < 120) return;

    // Dimensoes derivadas dos dados
    const sets = spec.sets;
    const setOrder = new Map(sets.map((s, i) => [s.name, i]));
    const intersections = sortIntersections(spec.intersections, state.sortKey, setOrder);
    const intersectionKeys = intersections.map((i) => i.key);
    const setNames = sets.map((s) => s.name);
    const labelWidth = Math.ceil(measureText(setNames, "500 12px system-ui, sans-serif")) + 20;
    const setBarWidth = Math.max(90, Math.min(170, availableWidth * 0.16));
    const leftWidth = setBarWidth + labelWidth;
    const axisWidth = 48;
    const columnStep = Math.max(16, Math.min(72,
      (availableWidth - leftWidth - axisWidth) / intersections.length));
    const matrixWidth = columnStep * intersections.length + axisWidth;
    const rowStep = 28;
    const matrixHeight = rowStep * sets.length + 40;
    const topHeight = 230;
    const dotRadius = Math.max(4, Math.min(7, columnStep * 0.2));
    const showBarLabels = columnStep >= 30;

    // Escalas de banda alinhadas entre os paineis
    const xBand = {domain: intersectionKeys, paddingInner: 0.22, paddingOuter: 0.11, align: 0};
    const yBand = {domain: setNames, paddingInner: 0.3, paddingOuter: 0.15};

    // Painel superior com o tamanho de cada intersecao
    const topPlot = Plot.plot({
      width: matrixWidth, height: topHeight,
      marginLeft: 0, marginRight: axisWidth, marginTop: 22, marginBottom: 6,
      style: {background: "transparent", overflow: "visible"},
      x: {...xBand, axis: null},
      y: {
        axis: "right", grid: true, nice: true, ticks: 5, tickSize: 0, tickPadding: 8,
        tickFormat: (v) => formatCompact.format(v), label: null
      },
      marks: [
        Plot.barY(intersections, {
          x: "key", y: "count", className: "upset-bar",
          fill: "var(--upset-accent)", rx: 3, insetTop: 0
        }),
        showBarLabels ? Plot.text(intersections, {
          x: "key", y: "count", text: (i) => formatCompact.format(i.count),
          dy: -8, className: "upset-bar-label", fill: "var(--upset-text-2)", fontSize: 10.5
        }) : null,
        Plot.ruleY([0], {stroke: "var(--upset-axis)"})
      ]
    });

    // Celulas da matriz: uma por par intersecao x conjunto
    const matrixCells = intersections.flatMap((i) => sets.map((s) => ({
      key: i.key, set: s.name, member: i.sets.includes(s.name)
    })));
    const memberCells = matrixCells.filter((c) => c.member);
    const emptyCells = matrixCells.filter((c) => !c.member);
    const connectors = intersections.filter((i) => i.degree > 1).map((i) => {
      const rows = i.sets.map((s) => setOrder.get(s));
      return {key: i.key, first: setNames[d3.min(rows)], last: setNames[d3.max(rows)]};
    });

    // Painel da matriz de pertinencia
    const matrixPlot = Plot.plot({
      width: matrixWidth, height: matrixHeight,
      marginLeft: 0, marginRight: axisWidth, marginTop: 0, marginBottom: 40,
      style: {background: "transparent"},
      x: {...xBand, axis: null},
      y: {...yBand, axis: null},
      marks: [
        Plot.cell(setNames.filter((_, k) => k % 2 === 0).flatMap((s) =>
          intersectionKeys.map((key) => ({key, set: s}))), {
          x: "key", y: "set", fill: "var(--upset-stripe)", inset: 0
        }),
        Plot.cell(matrixCells, {
          x: "key", y: "set", fill: "transparent", inset: 0, className: "upset-col-hit"
        }),
        Plot.dot(emptyCells, {
          x: "key", y: "set", r: dotRadius, fill: "var(--upset-empty)", className: "upset-empty"
        }),
        Plot.link(connectors, {
          x1: "key", x2: "key", y1: "first", y2: "last", className: "upset-link",
          stroke: "var(--upset-accent)", strokeWidth: Math.max(2, dotRadius * 0.55)
        }),
        Plot.dot(memberCells, {
          x: "key", y: "set", r: dotRadius, fill: "var(--upset-accent)",
          stroke: "var(--upset-surface)", strokeWidth: 1.5, className: "upset-member"
        }),
      ]
    });

    // Painel lateral com o tamanho de cada conjunto
    const setPlot = Plot.plot({
      width: leftWidth, height: matrixHeight,
      marginLeft: 8, marginRight: labelWidth, marginTop: 0, marginBottom: 40,
      style: {background: "transparent", overflow: "visible"},
      x: {
        reverse: true, nice: true, ticks: 3, tickSize: 0, tickPadding: 6, grid: true,
        tickFormat: (v) => formatCompact.format(v), label: spec.countLabel, labelAnchor: "center",
        labelArrow: "none", labelOffset: 32
      },
      y: {...yBand, axis: "right", tickSize: 0, tickPadding: 12, label: null},
      marks: [
        Plot.barX(sets, {
          y: "name", x: "size", className: "upset-set-bar",
          fill: "var(--upset-set)", rx: 3
        })
      ]
    });

    // Montagem dos paineis na grade
    const grid = root.querySelector(".upset-grid");
    grid.replaceChildren();
    grid.style.gridTemplateColumns = `${leftWidth}px ${matrixWidth}px`;
    const summary = document.createElement("div");
    summary.className = "upset-summary";
    summary.innerHTML =
      `<div class="upset-summary-value">${formatInteger.format(spec.total)}</div>` +
      `<div class="upset-summary-label">${escapeHtml(spec.countLabel)} em ` +
      `${spec.intersectionCount} combinaç${spec.intersectionCount === 1 ? "ão" : "ões"}</div>`;
    grid.append(summary, topPlot, setPlot, matrixPlot);

    // Liga os elementos desenhados aos dados, na ordem em que o Plot os criou
    const tag = (svg, selector, rows, field) => d3.select(svg).selectAll(selector)
      .each(function(_, k){ this.dataset[field] = rows[k]; });
    tag(topPlot, ".upset-bar rect", intersectionKeys, "key");
    tag(topPlot, ".upset-bar-label text", intersectionKeys, "key");
    tag(matrixPlot, ".upset-col-hit rect", matrixCells.map((c) => c.key), "key");
    tag(matrixPlot, ".upset-link line, .upset-link path", connectors.map((c) => c.key), "key");
    tag(matrixPlot, ".upset-member circle", memberCells.map((c) => c.key), "key");
    tag(matrixPlot, ".upset-member circle", memberCells.map((c) => c.set), "set");
    tag(matrixPlot, ".upset-empty circle", emptyCells.map((c) => c.key), "key");
    tag(setPlot, ".upset-set-bar rect", setNames, "set");
    d3.select(setPlot).selectAll("[aria-label='y-axis tick label'] text")
      .each(function(_, k){ this.dataset.set = setNames[k]; this.classList.add("upset-set-name"); });

    // Interacao: destaque cruzado entre os paineis e dica flutuante
    const tip = root.querySelector(".upset-tip");
    const byKey = new Map(intersections.map((i) => [i.key, i]));
    const bySet = new Map(sets.map((s) => [s.name, s]));
    const clearHighlight = () => {
      root.classList.remove("upset-focus");
      root.querySelectorAll(".is-on").forEach((e) => e.classList.remove("is-on"));
      tip.hidden = true;
    };
    const placeTip = (event, html) => {
      tip.innerHTML = html;
      tip.hidden = false;
      const box = root.getBoundingClientRect();
      const tipBox = tip.getBoundingClientRect();
      const left = Math.min(event.clientX - box.left + 14, box.width - tipBox.width - 4);
      const top = event.clientY - box.top - tipBox.height - 12;
      tip.style.left = `${Math.max(4, left)}px`;
      tip.style.top = `${top < 0 ? event.clientY - box.top + 18 : top}px`;
    };
    const focusIntersection = (event, key) => {
      const intersection = byKey.get(key);
      clearHighlight();
      root.classList.add("upset-focus");
      root.querySelectorAll(`[data-key="${CSS.escape(key)}"]`).forEach((e) => e.classList.add("is-on"));
      intersection.sets.forEach((s) => root.querySelectorAll(`.upset-set-bar [data-set="${CSS.escape(s)}"],` +
        ` .upset-set-name[data-set="${CSS.escape(s)}"]`).forEach((e) => e.classList.add("is-on")));
      placeTip(event, describeIntersection(intersection, spec));
    };
    const focusSet = (event, setName) => {
      clearHighlight();
      root.classList.add("upset-focus");
      root.querySelectorAll(`[data-set="${CSS.escape(setName)}"]`).forEach((e) => e.classList.add("is-on"));
      intersections.filter((i) => i.sets.includes(setName)).forEach((i) =>
        root.querySelectorAll(`.upset-bar [data-key="${CSS.escape(i.key)}"],` +
          ` .upset-bar-label [data-key="${CSS.escape(i.key)}"],` +
          ` .upset-link [data-key="${CSS.escape(i.key)}"]`).forEach((e) => e.classList.add("is-on")));
      placeTip(event, describeSet(bySet.get(setName), spec, intersections));
    };
    grid.onpointermove = (event) => {
      const target = event.target.closest("[data-key], [data-set]");
      if(!target) return clearHighlight();
      if(target.dataset.key) return focusIntersection(event, target.dataset.key);
      focusSet(event, target.dataset.set);
    };
    grid.onpointerleave = clearHighlight;
  }

  // Tabela acessivel com as mesmas intersecoes do grafico
  function drawTable(root, spec){
    const rows = spec.intersections.map((i) =>
      `<tr><td>${i.sets.map(escapeHtml).join(" + ")}</td><td>${i.degree}</td>` +
      `<td>${formatInteger.format(i.count)}</td>` +
      `<td>${formatPercent.format(i.count / spec.total)}</td></tr>`).join("");
    root.querySelector(".upset-table").innerHTML =
      `<table><thead><tr><th>Combinação</th><th>Grau</th>` +
      `<th>${escapeHtml(spec.countLabel)}</th><th>Participação</th></tr></thead>` +
      `<tbody>${rows}</tbody></table>`;
  }

  // Monta o componente, os controles e o redesenho por largura
  function render(root, spec){
    const state = {sortKey: "count"};
    const sortButtons = Object.entries(sortLabels).map(([key, label]) =>
      `<button type="button" data-sort="${key}" aria-pressed="${key === state.sortKey}">${label}</button>`
    ).join("");
    const notes = [];
    if(spec.omittedCount > 0){
      notes.push(`${spec.omittedCount} combinaç${spec.omittedCount === 1 ? "ão menor omitida" :
        "ões menores omitidas"} (${formatInteger.format(spec.omittedTotal)} ${escapeHtml(spec.countLabel).toLowerCase()})`);
    }
    if(spec.noneTotal > 0){
      notes.push(`${formatInteger.format(spec.noneTotal)} ${escapeHtml(spec.countLabel).toLowerCase()} ` +
        `fora de todos os conjuntos`);
    }
    root.innerHTML =
      `<div class="upset-head">` +
        (spec.title ? `<div class="upset-title">${escapeHtml(spec.title)}</div>` : "") +
        `<div class="upset-controls"><span>Ordenar por</span>` +
        `<div class="upset-segment" role="group">${sortButtons}</div>` +
        `<button type="button" class="upset-table-toggle" aria-expanded="false">Tabela</button></div>` +
      `</div>` +
      `<div class="upset-grid"></div>` +
      (notes.length ? `<div class="upset-note">${notes.join(" &middot; ")}</div>` : "") +
      `<div class="upset-table" hidden></div>` +
      `<div class="upset-tip" role="tooltip" hidden></div>`;

    // Troca de ordenacao e exibicao da tabela
    root.querySelectorAll("[data-sort]").forEach((button) => button.addEventListener("click", () => {
      state.sortKey = button.dataset.sort;
      root.querySelectorAll("[data-sort]").forEach((b) =>
        b.setAttribute("aria-pressed", String(b === button)));
      drawPanels(root, spec, state);
    }));
    const tableToggle = root.querySelector(".upset-table-toggle");
    tableToggle.addEventListener("click", () => {
      const table = root.querySelector(".upset-table");
      if(!table.innerHTML) drawTable(root, spec);
      table.hidden = !table.hidden;
      tableToggle.setAttribute("aria-expanded", String(!table.hidden));
    });

    // Redesenha quando a largura muda, inclusive ao sair de uma aba oculta
    let lastWidth = -1;
    new ResizeObserver(() => {
      if(root.clientWidth === lastWidth) return;
      lastWidth = root.clientWidth;
      drawPanels(root, spec, state);
    }).observe(root);
  }

  window.GpcUpSet = {render};
})();
