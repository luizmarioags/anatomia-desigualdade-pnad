# Funcoes auxiliares: caminhos, mensagens e verificacoes de premissas.
`%||%` <- function(a, b) if (is.null(a)) b else a
assert <- function(ok, msg) if (!isTRUE(ok)) stop(msg, call. = FALSE)
require_packages <- function(pkgs) {
  missing <- pkgs[!vapply(pkgs, requireNamespace, logical(1), quietly = TRUE)]
  if (length(missing)) stop("Pacotes ausentes: ", paste(missing, collapse = ", "),
                            ". Instale-os manualmente antes de executar.", call. = FALSE)
}
log_info <- function(...) message(format(Sys.time(), "[%Y-%m-%d %H:%M:%S] "), paste0(..., collapse = ""))
write_csv <- function(x, filename) {
  dir.create(dirname(filename), showWarnings = FALSE, recursive = TRUE)
  data.table::fwrite(data.table::as.data.table(x), filename, na = "NA", bom = TRUE)
}
all_positive <- function(x) is.finite(x) & x > 0
# Converte chaves codificadas como inteiros sem aceitar conversoes silenciosas.
# Parquet/Arrow podem entregar Ano, Trimestre e UF como character, integer, double
# ou factor. Evita o erro data.table::bmerge "integer versus character".
# Exemplos aceitos: 2012, "2012", " 2012 ", "01". Valores ausentes,
# fracionarios, letras ou numeros fora do limite integer interrompem o processo.
integer_key_strict <- function(x, key, context) {
  original_type <- paste(class(x), collapse = "/")
  if (!is.atomic(x) && !is.factor(x)) {
    stop(context, ": ", key, " possui tipo nao suportado: ", original_type,
         call. = FALSE)
  }
  if (is.numeric(x)) {
    bad <- !is.finite(x) | x != floor(x) |
      x < 0 | x > .Machine$integer.max
    if (any(bad)) {
      stop(context, ": ", key, " contem ", sum(bad),
           " valores ausentes, negativos, fracionarios ou invalidos; exemplos: ",
           paste(head(unique(as.character(x[bad])), 5L), collapse = ", "),
           call. = FALSE)
    }
    return(as.integer(x))
  }
  v <- trimws(as.character(x)) # IMPORTANTE: converter factor pelo rotulo
  bad <- is.na(v) | !grepl("^[0-9]+$", v)
  parsed <- suppressWarnings(as.integer(v))
  bad <- bad | is.na(parsed)
  if (any(bad)) {
    stop(context, ": ", key, " contem ", sum(bad),
         " codigos de identificador invalidos (tipo ", original_type,
         "); exemplos: ", paste(head(unique(v[bad]), 5L), collapse = ", "),
         call. = FALSE)
  }
  parsed
}

in_group <- function(x, values) !is.na(x) & x %in% values
assert_columns <- function(d, columns, context) {
  absent <- setdiff(columns, names(d))
  assert(!length(absent), paste0(context, ": variaveis ausentes: ", paste(absent, collapse = ", ")))
}
metadata_file <- function(path) data.frame(arquivo = normalizePath(path, winslash = "/", mustWork = TRUE),
                                           bytes = file.info(path)$size,
                                           md5 = unname(tools::md5sum(path)), stringsAsFactors = FALSE)
UF_CODES <- c(11:17, 21:29, 31:33, 35, 41:43, 50:53)
UF_LABELS <- c("RO", "AC", "AM", "RR", "PA", "AP", "TO", "MA", "PI", "CE", "RN",
               "PB", "PE", "AL", "SE", "BA", "MG", "ES", "RJ", "SP", "PR", "SC",
               "RS", "MS", "MT", "GO", "DF")
region_from_uf <- function(uf) {
  c("Norte", "Nordeste", "Sudeste", "Sul", "Centro-Oeste")[match(uf %/% 10, 1:5)]
}
