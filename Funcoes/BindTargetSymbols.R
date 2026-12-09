# Acrescenta aos valores do tar_map uma coluna por alvo de outra fase, com o nome do
# alvo da tabela (ex.: read_layout -> read_layout_TST01). Assim o tar_map de uma fase
# liga cada tabela aos alvos da mesma tabela criados por outra fase.
BindTargetSymbols <- function(tableValues, targetNames){
  for(targetName in targetNames){
    tableValues[[targetName]] <- rlang::syms(make.names(paste(targetName, tableValues$table_code, sep = "_")))
  }
  tableValues
}
####
## Fim
#
