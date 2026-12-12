BuildPipelineExtraction <- function(){

  ## Monta os targets da fase Extraction
  pipelineExtraction <- tar_plan(

    ## Extracting: arquivos da tabela extraidos do ZIP

    # Extrai do ZIP o arquivo de dados da tabela e devolve sua descricao
    sourceDataFile = ExtractSourceDataFile(
      sourceZip = sourceZip
    ),
    # Extrai do ZIP o arquivo de layout da tabela e devolve seu caminho
    sourceLayoutFile = ExtractSourceLayoutFile(
      sourceZip = sourceZip
    ),

    ## Staging: layout lido e dados levados ao motor de processamento

    # Le o layout e devolve a definicao das colunas do arquivo de dados
    sourceLayout = ReadSourceLayout(
      sourceLayoutFile = sourceLayoutFile
    ),
    # Carrega o arquivo de dados conforme o layout e devolve a tabela de stage
    stageTable = StageSourceData(
      sourceDataFile = sourceDataFile,
      sourceLayout   = sourceLayout
    )
  )

  # Retorna a lista de targets da fase Extraction para o BuildPipeline
  return(pipelineExtraction)
}
####
## Fim
#
