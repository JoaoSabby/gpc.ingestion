#' @title Embutir em data URI os arquivos referenciados por uma folha de estilo
#'
#' @usage
#' EmbedCssUrls(styleText, styleDir)
#'
#' @description
#' Troca cada referência \code{url()} a arquivo local da folha de estilo pelo conteúdo
#' do arquivo em data URI, para que o HTML fique autocontido.
#'
#' @details
#' Referências a data URI, endereço externo ou âncora ficam como estão (as externas são
#' barradas na gravação do HTML). Arquivo local ausente interrompe com
#' \code{cli_abort()}. O tipo MIME vem da extensão (fontes WOFF, WOFF2, TTF, OTF, EOT e
#' imagens SVG, PNG, GIF e JPEG); extensão desconhecida vira
#' \code{application/octet-stream}.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(EmbedCssUrls, code = FALSE), "EmbedCssUrls")`
#'
#' @param styleText Texto com o conteúdo da folha de estilo.
#' @param styleDir Texto com a pasta da folha de estilo, base dos caminhos relativos.
#'
#' @return Texto da folha de estilo com as referências locais embutidas.
#'
#' @seealso \code{\link{SaveHtmlStandalone}}
#'
#' @references
#' Masinter, L. (1998). RFC 2397: The "data" URL scheme.
#' \url{https://www.rfc-editor.org/rfc/rfc2397}
#'
#' W3C. CSS Values and Units Module Level 3: URLs.
#' \url{https://www.w3.org/TR/css-values-3/#urls}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' embeddedText <- EmbedCssUrls(styleText = styleText, styleDir = "assets/css")
#' }
#'
#' @export
EmbedCssUrls <- function(styleText, styleDir){

  ## Localiza as referencias url() da folha de estilo

  # Referencias distintas no texto do estilo
  styleUrls <- unique(str_extract_all(styleText, "url\\(\\s*['\"]?[^'\")]+['\"]?\\s*\\)")[[1L]])

  # Estilo sem referencias fica como esta
  if(length(styleUrls) == 0L){
    return(styleText)
  }

  # Caminho de cada referencia, sem url(), aspas, consulta e ancora
  urlPaths <- str_remove_all(styleUrls, "^url\\(\\s*['\"]?|['\"]?\\s*\\)$")

  # Arquivo de cada referencia, sem consulta e ancora
  urlFiles <- file.path(styleDir, str_remove(urlPaths, "[?#].*$"))

  # Referencia a arquivo local, e nao a data URI, endereco externo ou ancora
  isLocal <- !str_detect(urlPaths, "^(data:|https?:|//|#)")

  # Arquivos locais ausentes
  missingFiles <- urlFiles[isLocal & !file.exists(urlFiles)]

  # Interrompe quando falta algum arquivo local
  if(length(missingFiles) > 0L){
    cli_abort("Arquivos do CSS não encontrados: {.path {missingFiles}}.", call = caller_env())
  }

  ## Identifica o tipo de cada arquivo pela extensao

  # Tipos conhecidos
  mimeTypes <- c(
    woff2 = "font/woff2",
    woff  = "font/woff",
    ttf   = "font/ttf",
    otf   = "font/otf",
    eot   = "application/vnd.ms-fontobject",
    svg   = "image/svg+xml",
    png   = "image/png",
    gif   = "image/gif",
    jpg   = "image/jpeg",
    jpeg  = "image/jpeg"
  )

  # Tipo de cada arquivo; desconhecido vira binario generico
  urlMimes <- unname(mimeTypes[str_to_lower(str_match(urlFiles, "\\.([A-Za-z0-9]+)$")[, 2L])])
  urlMimes[is.na(urlMimes)] <- "application/octet-stream"

  ## Converte os arquivos locais em data URI; as externas ficam e sao barradas na gravacao
  dataUris <- pmap_chr(
    .l = list(styleUrls, urlFiles, urlMimes, isLocal),
    .f = function(styleUrl, urlFile, urlMime, isLocalFile){

      # Referencia externa permanece
      if(!isLocalFile){
        return(styleUrl)
      }

      # Conteudo do arquivo em base64
      fileBase64 <- base64_enc(readBin(urlFile, "raw", file.size(urlFile)))

      # Monta a referencia como data URI
      dataUri <- paste0("url(data:", urlMime, ";base64,", fileBase64, ")")

      # Retorna a referencia como data URI
      return(dataUri)
    }
  )

  ## Substitui cada referencia pela sua data URI
  embeddedText <- str_replace_all(
    string = styleText,
    pattern = fixed(set_names(dataUris, styleUrls))
  )

  # Retorna o estilo com os arquivos locais embutidos
  return(embeddedText)
}
####
## Fim
#
