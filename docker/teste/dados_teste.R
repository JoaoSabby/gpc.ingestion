#' @title Layouts e linhas sintéticas do teste integrado
#'
#' @description
#' Define as colunas dos layouts das quatro tabelas de teste, no formato do layout da
#' extração, e as linhas sintéticas da `TST_BORDA` e da `TST_MOVIMENTO`.
#'
#' @details
#' Lido por `docker/teste/preparar_teste.R` e `docker/teste/executar_teste.R`. Cada layout
#' é uma tabela com `CAMPO`, `TIPO` (`DATA`, `DATAHORA`, `CARACTER`, `NUMERICO`), `TAM`,
#' `DEC` e `FORMATO`, convertida em texto por `ComposeTestLayout()`. As datas seguem o
#' `FORMATO` do layout: `YYYYMMDD` em `DATA` e `DD/MM/YYYY HH24:MI:SS.FF` (nove dígitos de
#' fração) em `DATAHORA`. Todos os dados são fictícios.
#'
#' @references
#' Nenhuma referência verificável identificada.
#'
#' @md
#'
#' @author
#' {{< include /authors/authors.qmd >}}

# Layout da TST_CONTA (APPEND)
layoutConta <- tibble(
  CAMPO = c("SEQUENCIA_CLIENTE", "COD_SITUACAO", "VALOR", "DATA_ABERTURA"),
  TIPO = c("NUMERICO", "CARACTER", "NUMERICO", "DATA"),
  TAM = c(10L, 1L, 12L, 8L),
  DEC = c(0L, 0L, 2L, 0L),
  FORMATO = c("", "", "", "YYYYMMDD")
)

# Layout da TST_CANAL (UPSERT)
layoutCanal <- tibble(
  CAMPO = c("COD_CANAL", "DESC_CANAL"),
  TIPO = c("NUMERICO", "CARACTER"),
  TAM = c(2L, 20L),
  DEC = c(0L, 0L),
  FORMATO = c("", "")
)

# Layout da TST_BORDA (UPSERT)
layoutBorda <- tibble(
  CAMPO = c("CHAVE", "VALOR_N", "INSTANTE", "DATA_D", "TEXTO", "TEXTO2"),
  TIPO = c("NUMERICO", "NUMERICO", "DATAHORA", "DATA", "CARACTER", "CARACTER"),
  TAM = c(10L, 38L, 29L, 8L, 4L, 10L),
  DEC = c(0L, 10L, 0L, 0L, 0L, 0L),
  FORMATO = c("", "", "DD/MM/YYYY HH24:MI:SS.FF", "YYYYMMDD", "", "")
)

# Layout da TST_MOVIMENTO (APPEND)
layoutMovimento <- tibble(
  CAMPO = c("DATA_REFERENCIA", "ID_MOVIMENTO", "INSTANTE", "VALOR", "TAXA", "MEDIDA", "TIPO",
    "DESCRICAO", "DATA_LANCAMENTO"),
  TIPO = c("DATA", "NUMERICO", "DATAHORA", "NUMERICO", "NUMERICO", "NUMERICO", "CARACTER",
    "CARACTER", "DATA"),
  TAM = c(8L, 12L, 29L, 15L, 10L, 12L, 1L, 30L, 8L),
  DEC = c(0L, 0L, 0L, 6L, 4L, 3L, 0L, 0L, 0L),
  FORMATO = c("YYYYMMDD", "", "DD/MM/YYYY HH24:MI:SS.FF", "", "", "", "", "", "YYYYMMDD")
)

# Linhas da TST_BORDA: escala acima de 10, fracao acima de seis digitos, mes 13, texto
# acima do limite e numero invalido sao rejeitados
bordaLines <- c(
  "1;1.5;01/01/2026 10:00:00.123000000;20260101;abcd;ok",
  "2;1.12345678901;;;;",
  "3;2;01/01/2026 10:00:00.123400000;;;",
  "4;2;01/01/2026 10:00:00.123456789;;;",
  "5;2;;20261301;;",
  "6;2;;;ééééé;",
  "7;2;;;;éééééééé",
  "16777216;3;;;;",
  "9;infinity;;;;",
  "10;2;;20260101;;",
  "11;123456789012345678.1234567891;;;;"
)

# Linhas sinteticas da TST_MOVIMENTO: virgula decimal nas linhas pares e quatro linhas
# invalidas no fim (mes errado, CHECK, escala acima de 4 casas e DATAHORA impossivel)
ComposeMovimentoLines <- function(dataReferencia, rowCount){
  movimentoIds <- seq_len(rowCount)
  movimentoDays <- str_pad(movimentoIds %% 28L + 1L, 2L, pad = "0")
  movimentoTaxas <- as.character(round(movimentoIds / 7, 4L))
  isEven <- (movimentoIds %% 2L == 0L)
  movimentoTaxas[isEven] <- chartr(".", ",", movimentoTaxas[isEven])
  movimentoLines <- paste(
    dataReferencia,
    movimentoIds,
    paste0(
      movimentoDays, "/", str_sub(dataReferencia, 5L, 6L), "/", str_sub(dataReferencia, 1L, 4L),
      " ", str_pad(movimentoIds %% 24L, 2L, pad = "0"), ":15:30.",
      str_pad(movimentoIds, 6L, pad = "0"), "000"
    ),
    movimentoIds * 1.5 + 0.000001,
    movimentoTaxas,
    movimentoIds * 1e-3,
    c("C", "D")[movimentoIds %% 2L + 1L],
    paste("Lançamento nº", movimentoIds),
    paste0("202601", movimentoDays),
    sep = ";"
  )
  c(
    movimentoLines,
    paste0("20250101;", rowCount + 1L, ";;1;1;1;C;mes errado;"),
    paste0(dataReferencia, ";", rowCount + 2L, ";;1;1;1;X;tipo fora do dominio;"),
    paste0(dataReferencia, ";", rowCount + 3L, ";;1;1,12345;1;D;escala;"),
    paste0(dataReferencia, ";", rowCount + 4L, ";01/13/2026 00:00:00.000000000;1;1;1;C;instante;")
  )
}

####
## Fim
#
