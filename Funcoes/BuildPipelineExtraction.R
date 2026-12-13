BuildPipelineExtraction <- function(){

  ## Monta os targets da fase Extraction
  pipelineExtraction <- tar_plan(

    ## Extracting: arquivos da tabela extraidos do ZIP

    # Extrai do ZIP o arquivo de dados da tabela e devolve sua descricao
    sourceDataFile = ExtractSourceDataFile(
      sourceBatch = sourceBatch
    ),
    # Extrai do ZIP o arquivo de layout da tabela e devolve seu caminho
    sourceLayoutFile = ExtractSourceLayoutFile(
      sourceBatch = sourceBatch
    ),

    ## Loading: layout lido e TXT carregado no lote bruto

    # Le o layout e devolve as colunas do arquivo de dados
    sourceDataLayout = LoadSourceDataLayout(
      sourceLayoutFile = sourceLayoutFile
    ),
    # Carrega o TXT conforme o layout e devolve o lote bruto
    rawBatch = LoadSourceData(
      sourceBatch      = sourceBatch,
      sourceDataFile   = sourceDataFile,
      sourceDataLayout = sourceDataLayout
    ),
    # Remove a pasta dos TXT extraidos, ja lidos pelos dois nos anteriores
    extractedTxt = RemoveExtractedTxt(
      sourceDataLayout = sourceDataLayout,
      rawBatch         = rawBatch
    )
  )

  # Retorna a lista de targets da fase Extraction para o BuildPipeline
  return(pipelineExtraction)
}
####
## Fim
#
