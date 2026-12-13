CountLinesTxt <- function(txtFiles, fileInfo = FALSE){

  ## Conta as linhas de cada arquivo pelo sistema operacional, sem depender do R nem do DuckDB
  lineCounts <- map(
    .x = txtFiles,
    .f = function(txtFile){

      # Arquivo presente no caminho informado
      isTxtFile <- file.exists(txtFile)

      # Arquivo ausente: contagem desconhecida, com situacao de erro
      if(!isTxtFile){

        # Monta a linha do arquivo ausente
        missingCount <- tibble(
          TXT_FILE     = txtFile,
          LINE_COUNT   = NA_integer64_,
          SIZE_MB      = NA_real_,
          SIZE_GB      = NA_real_,
          COUNT_STATUS = "error"
        )

        # Retorna a linha do arquivo ausente
        return(missingCount)
      }

      # Tamanho do arquivo em bytes
      sizeBytes <- file.size(txtFile)

      # Quebras de linha contadas pelo wc, com o arquivo na entrada padrao
      newlineText <- str_trim(system2(
        command = "wc",
        args    = "-l",
        stdin   = txtFile,
        stdout  = TRUE
      ))

      # Saida do wc formada so por digitos
      isNewlineCount <- grepl("^[0-9]+$", newlineText)

      # Saida invalida: contagem desconhecida, com situacao de erro
      if(!isNewlineCount){

        # Monta a linha da contagem invalida
        invalidCount <- tibble(
          TXT_FILE     = txtFile,
          LINE_COUNT   = NA_integer64_,
          SIZE_MB      = sizeBytes / 1024^2,
          SIZE_GB      = sizeBytes / 1024^3,
          COUNT_STATUS = "error"
        )

        # Retorna a linha da contagem invalida
        return(invalidCount)
      }

      # Quebras de linha em inteiro de 64 bits
      newlineCount <- as.integer64(newlineText)

      # Ultimo byte do arquivo; arquivo vazio nao tem ultimo byte
      lastByte <- raw(0L)

      # Arquivo com conteudo: le o ultimo byte
      if(sizeBytes > 0){

        # Abre o arquivo em modo binario e garante o fechamento
        txtConnection <- file(txtFile, open = "rb")
        on.exit(close(txtConnection), add = TRUE)

        # Posiciona no ultimo byte
        seek(con = txtConnection, where = sizeBytes - 1)

        # Le o ultimo byte
        lastByte <- readBin(con = txtConnection, what = "raw", n = 1L)
      }

      # Ultima linha sem quebra no fim, que o wc nao conta
      hasOpenLastLine <- (length(lastByte) == 1L) && (lastByte != as.raw(10L))

      # Linhas do arquivo: quebras mais a ultima linha sem quebra
      lineCount <- newlineCount + as.integer64(hasOpenLastLine)

      # Monta a linha do arquivo contado
      fileCount <- tibble(
        TXT_FILE     = txtFile,
        LINE_COUNT   = lineCount,
        SIZE_MB      = sizeBytes / 1024^2,
        SIZE_GB      = sizeBytes / 1024^3,
        COUNT_STATUS = "ok"
      )

      # Retorna a linha do arquivo contado
      return(fileCount)
    }
  ) |>
    list_rbind()

  ## Define o retorno: a tabela com as informacoes dos arquivos ou so as contagens

  # Retorno padrao: tabela com as informacoes dos arquivos
  countResult <- lineCounts

  # Sem informacoes dos arquivos, so as contagens na ordem dos arquivos informados
  if(!fileInfo){
    countResult <- lineCounts$LINE_COUNT
  }

  # Retorna as contagens, com ou sem as informacoes dos arquivos
  return(countResult)
}
####
## Fim
#
