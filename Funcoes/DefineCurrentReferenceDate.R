DefineCurrentReferenceDate <- function(pipelineConfig){

  ## ZIPs presentes na entrada e a data de cada um
  zipNames <- list.files(pipelineConfig$path_input, pattern = pipelineConfig$zip_name_regex)
  if(length(zipNames) == 0L){
    cli_abort("Nenhum ZIP na entrada {.path {pipelineConfig$path_input}}.", call = caller_env())
  }
  zipDates <- as.Date(sub(pipelineConfig$zip_name_regex, "\\2", zipNames), "%Y%m%d")

  ## O mes corrente e o mais antigo ainda na entrada
  min(zipDates)
}
####
## Fim
#
