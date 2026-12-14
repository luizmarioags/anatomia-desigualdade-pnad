# ETAPA 1.1 - INVENTARIO DAS FONTES OFICIAIS (ZIPs, inputs e dicionarios do IBGE).
# Adaptacao do modulo original R/pipeline_desigualdade_novo_v1/01_inventario_fontes.R,
# mantendo as mesmas regras de correspondencia ano-visita-entrada:
#   ZIP . . . dados/zip_files/PNADC_<ano>_visita<v>_<N>.zip
#   input . . dados/docs/inputs/input_PNADC_<ep>_visita<v>_<data>.txt
#   dic  . . . dados/docs/dics/dicionario_PNADC_microdados_<ep>_visita<v>_<data>.xls
#   ep  . . . "2012_a_2014" para 2012-2014; o proprio ano a partir de 2015.
ler_input_base <- function(f) {
  z <- readLines(f, warn = FALSE, encoding = "latin1"); z <- trimws(z[grepl("^\\s*@", z)])
  p <- strsplit(z, "[[:space:]]+")
  d <- data.table::rbindlist(lapply(p, function(x) data.frame(inicio = as.integer(sub("@", "", x[1], fixed = TRUE)),
                                                              variavel = x[2], formato = x[3])))
  d[, largura := as.integer(sub("\\..*$", "", gsub("\\$", "", formato)))]
  d[, tipo := ifelse(grepl("$", formato, fixed = TRUE), "character", "numeric")]
  stopifnot(!anyNA(d$inicio), !anyDuplicated(d$variavel), all(d$largura > 0))
  d
}
ler_dic_base <- function(f) {
  z <- as.data.frame(suppressMessages(readxl::read_excel(f, col_names = FALSE, col_types = "text", .name_repair = "unique")), stringsAsFactors = FALSE)
  vars <- trimws(z[[3]]); inicio <- which(!is.na(vars) & grepl("^(Ano|Trimestre|UF|Capital|RM_RIDE|UPA|Estrato|[VvSs][A-Za-z0-9]+|posest.*)$", vars))
  data.table::rbindlist(lapply(seq_along(inicio), function(j) {
    i <- inicio[j]; fim <- if (j == length(inicio)) nrow(z) else inicio[j + 1] - 1L
    bloco <- z[i:fim, , drop = FALSE]; desc <- z[i, 5]; unidade <- paste(unlist(bloco[, 6:7]), collapse = " | ")
    monetaria <- grepl("rendimento|receb|produtos|mercadorias", desc, ignore.case = TRUE) &&
      grepl("R\\$|em reais", unidade, ignore.case = TRUE) && !grepl("Faixa de|classes de", desc, ignore.case = TRUE)
    data.frame(variavel = vars[i], descricao = desc, unidade_documental = unidade, monetaria = monetaria,
               periodo = z[i, 8], linha_dicionario = i)
  }))
}
matriz_fontes_base <- function(ctx, anos) {
  ins <- list.files(ctx$inputs, "^input_.*\\.txt$", full.names = TRUE)
  dics <- list.files(ctx$dics, "\\.xls", full.names = TRUE)
  stopifnot(length(ins) > 0, length(dics) > 0)
  data.table::rbindlist(lapply(anos, function(a) {
    v <- unname(ctx$visits[as.character(a)]); ep <- if (a <= 2014) "2012_a_2014" else as.character(a)
    z <- base_unico(list.files(ctx$zip, sprintf("^PNADC_%d_visita%d_[0-9]+\\.zip$", a, v), full.names = TRUE), paste("ZIP", a))
    inp <- base_unico(ins[grepl(paste0("_", ep, "_visita", v, "(_|\\.)"), basename(ins))], paste("input", a))
    dic <- base_unico(dics[grepl(paste0("_", ep, "_visita", v, "(_|\\.)"), basename(dics))], paste("dicionario", a))
    membros <- utils::unzip(z, list = TRUE); m <- base_unico(membros$Name[grepl("\\.txt$", membros$Name, ignore.case = TRUE)], paste("membro TXT", a))
    if (!grepl(as.character(a), m) || !grepl(paste0("visita", v), m, ignore.case = TRUE)) stop("Membro ambiguo: ", m)
    data.frame(ano = a, visita = v, zip = z, txt_membro = m, txt_bytes = membros$Length[match(m, membros$Name)],
               input = inp, dicionario = dic, zip_sha = base_sha(z), input_sha = base_sha(inp), dic_sha = base_sha(dic),
               status = "fontes_localizadas")
  }))
}
