BuildPipelineExtraction <- function(){

  ## Monta os targets da fase Extraction
  pipelineExtraction <- tar_plan(

    ## Setting up: schema de trabalho criado depois da Verification

    # Cria o schema dk.INGESTION e devolve a descricao da carga com o hash do ZIP
    workSchema = CreateWorkSchema(
      sourceZip = sourceZip,
      sourceZipHash = sourceZipHash,
      targetTable = targetTable
    ),

    ## Extracting: arquivos da tabela extraidos do ZIP

    # Extrai do ZIP o arquivo de dados da tabela e devolve sua descricao
    sourceDataFile = ExtractSourceDataFile(
      workSchema = workSchema
    ),

    ## Registering: entrega registrada no manifesto

    # Grava o manifesto em EXTRACTED; no MERGE com o arquivo da ultima entrega, conclui e
    # encerra o pipeline
    ingestManifest = CreateManifest(
      workSchema = workSchema,
      sourceDataFile = sourceDataFile
    ),

    ## Loading: layout extraido e lido, estrutura de destino lida e TXT carregado na tabela
    ## tipada

    # Extrai do ZIP o arquivo de layout da tabela, depois do manifesto, e devolve seu caminho
    sourceLayoutFile = ExtractSourceLayoutFile(
      ingestManifest = ingestManifest
    ),
    # Le chave, colunas, data types e CHECKs da tabela de destino
    tableStructure = ReadTableStructureOracle(
      targetTable = targetTable
    ),
    # Le o layout e devolve as colunas do arquivo de dados com tipo e formato
    sourceDataLayout = LoadSourceDataLayout(
      sourceLayoutFile = sourceLayoutFile
    ),
    # Carrega o TXT na tabela tipada, com o registro bruto e os apontamentos de cada linha
    sourceTable = LoadSourceData(
      ingestManifest = ingestManifest,
      sourceDataFile = sourceDataFile,
      sourceDataLayout = sourceDataLayout,
      tableStructure = tableStructure
    )
  )

  # Retorna a lista de targets da fase Extraction para o BuildPipeline
  return(pipelineExtraction)
}
####
## Fim
#
