EmbedCssUrls <- function(styleText, styleDir){

  ## Referencias url() da folha de estilo e os arquivos locais correspondentes
  styleUrls <- unique(regmatches(
    styleText, gregexpr("url\\(\\s*['\"]?[^'\")]+['\"]?\\s*\\)", styleText)
  )[[1]])
  urlPaths <- gsub("^url\\(\\s*['\"]?|['\"]?\\s*\\)$", "", styleUrls)
  urlFiles <- file.path(styleDir, sub("[?#].*$", "", urlPaths))
  isLocal <- !grepl("^(data:|https?:|//|#)", urlPaths)
  missingFiles <- urlFiles[isLocal & !file.exists(urlFiles)]
  if(length(missingFiles) > 0L){
    cli_abort("Arquivos do CSS nao encontrados: {.path {missingFiles}}.", call = caller_env())
  }

  ## Tipo de cada arquivo pela extensao
  mimeTypes <- c(
    woff2 = "font/woff2", woff = "font/woff", ttf = "font/ttf", otf = "font/otf",
    eot = "application/vnd.ms-fontobject", svg = "image/svg+xml", png = "image/png",
    gif = "image/gif", jpg = "image/jpeg", jpeg = "image/jpeg"
  )
  urlMimes <- unname(mimeTypes[tolower(tools::file_ext(urlFiles))])
  urlMimes[is.na(urlMimes)] <- "application/octet-stream"

  ## Arquivos locais viram data URI; as externas ficam e sao barradas na gravacao da pagina
  dataUris <- vapply(seq_along(urlFiles), function(urlIndex){
    if(!isLocal[urlIndex]){
      return(styleUrls[urlIndex])
    }
    sprintf(
      "url(data:%s;base64,%s)",
      urlMimes[urlIndex],
      base64_enc(readBin(urlFiles[urlIndex], "raw", file.size(urlFiles[urlIndex])))
    )
  }, character(1))

  Reduce(
    function(currentText, urlIndex){
      gsub(styleUrls[urlIndex], dataUris[urlIndex], currentText, fixed = TRUE)
    },
    seq_along(styleUrls),
    styleText
  )
}
####
## Fim
#
