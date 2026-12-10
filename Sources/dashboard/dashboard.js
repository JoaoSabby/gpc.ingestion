/* Interacao do painel da ingestao: seletor de tabela, seletor de mes do perfil e
   redimensionamento dos graficos quando uma aba ou tabela passa a ser exibida */
(function () {

  // Redimensiona os graficos depois que o conteudo visivel muda
  function resizeCharts() {
    window.dispatchEvent(new Event("resize"));
  }

  // Exibe apenas os paineis da tabela escolhida
  function showTable(tableName) {
    document.querySelectorAll(".gi-table-panel").forEach(function (tablePanel) {
      tablePanel.hidden = tablePanel.dataset.table !== tableName;
    });
    resizeCharts();
  }

  // Filtra a tabela do perfil pelo mes escolhido; repete enquanto a tabela nao foi montada
  function filterProfileMonth(monthSelect, attemptsLeft) {
    try {
      Reactable.setFilter(monthSelect.dataset.target, "DATA_REFERENCIA", monthSelect.value);
    } catch (filterError) {
      if (attemptsLeft > 0) {
        window.setTimeout(function () { filterProfileMonth(monthSelect, attemptsLeft - 1); }, 100);
      }
    }
  }

  document.addEventListener("DOMContentLoaded", function () {
    var tableSelect = document.getElementById("gi-table-select");
    if (tableSelect) {
      tableSelect.addEventListener("change", function () { showTable(tableSelect.value); });
      showTable(tableSelect.value);
    }
    document.querySelectorAll(".gi-month-select").forEach(function (monthSelect) {
      monthSelect.addEventListener("change", function () { filterProfileMonth(monthSelect, 0); });
      filterProfileMonth(monthSelect, 50);
    });
    document.addEventListener("shown.bs.tab", resizeCharts);
  });
})();
