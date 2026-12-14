# ETAPA 1: leitura estrita dos microdados e dos deflatores oficiais.
# Nunca substitui A5 por A1 nem completa uma coluna obrigatoria com zeros.
parquet_path <- function(cfg, year) {
  visit <- unname(cfg$visits[as.character(year)])
  assert(length(visit) == 1L && !is.na(visit) && visit %in% c(1L, 5L),
         paste("Visita nao configurada para", year))
  file.path(cfg$data_root, cfg$data_subdir, sprintf("PNADC_%d_A%d.parquet", year, visit))
}

load_deflators <- function(cfg) {
  path <- file.path(cfg$data_root, cfg$deflator_relative)
  assert(file.exists(path), paste("Deflator inexistente:", path))
  if (grepl("\\.csv$", path, ignore.case = TRUE)) {
    x <- data.table::fread(path)
  } else {
    require_packages("readxl")
    x <- data.table::as.data.table(readxl::read_excel(path))
  }
  data.table::setnames(x, names(x), tolower(trimws(names(x))))
  if ("trim" %in% names(x)) data.table::setnames(x, "trim", "trimestre")
  assert_columns(x, c("ano", "trimestre", "uf", "co2", "co2e"), "Deflatores")
  # As chaves do Excel podem ter classe character/factor, e as do Parquet
  # podem ter classe diferente. A normalizacao rigorosa evita joins ambiguos.
  x <- x[, .(Ano = integer_key_strict(ano, "Ano", "Deflatores"),
             Trimestre = integer_key_strict(trimestre, "Trimestre", "Deflatores"),
             UF = integer_key_strict(uf, "UF", "Deflatores"),
             CO2 = as.numeric(co2), CO2e = as.numeric(co2e))]
  assert(all(x$Trimestre %in% 1:4), "Deflatores: trimestre fora de 1:4.")
  assert(all(x$UF %in% UF_CODES), "Deflatores: UF fora das 27 UFs.")
  assert(nrow(x) > 0 && !anyDuplicated(x, by = c("Ano", "Trimestre", "UF")),
         "Deflator duplicado em ano-trimestre-UF.")
  assert(all(all_positive(x$CO2)) && all(all_positive(x$CO2e)), "Deflator invalido/ausente.")
  attr(x, "proveniencia") <- metadata_file(path)
  x
}

read_year <- function(cfg, year) {
  path <- parquet_path(cfg, year)
  assert(file.exists(path), paste0("Parquet obrigatorio nao encontrado: ", path,
          " | Consulte a politica de visitas. Nenhuma visita alternativa sera adotada."))
  require_packages(c("arrow", "data.table"))
  cols <- arrow::ParquetFileReader$create(path)$GetSchema()$names
  # Sinalizadores de bases previamente deflacionadas: evitar dupla atualizacao.
  already_deflated <- intersect(c("deflator_aplicado", "fator_efetivo", "rendas_reais_aplicadas"), cols)
  assert(!length(already_deflated), paste("Parquet aparentemente ja deflacionado:",
         paste(already_deflated, collapse=", "), "| revise a origem antes de continuar."))
  req <- unique(c("Ano", "Trimestre", "UF", cfg$psu, cfg$stratification,
                  "V1008", "V1014", "V2003", "V2005", "V2007", "V2009", "V2010",
                  "VD3004", "VD4001", "VD4002", "VD4007", "VD4011", "V1022",
                  "VD4017", "VD4019", "VD4020", "VD4022", "VD5002", cfg$weight))
  assert_columns(data.frame(matrix(ncol = length(cols), nrow = 0, dimnames = list(NULL, cols))),
                 req, paste("Parquet", year))
  optional <- intersect(c("V1016", paste0("flag_zero_original_", c("VD4017", "VD4019", "VD4020", "VD4022", "VD5002"))), cols)
  d <- data.table::as.data.table(arrow::read_parquet(path, col_select = unique(c(req, optional))))
  # IMPORTANTE: Arrow pode devolver Ano como character mesmo quando o
  # deflator tem Ano integer. Normalizar as tres chaves ANTES das validacoes.
  for (key in c("Ano", "Trimestre", "UF")) {
    data.table::set(d, j = key,
      value = integer_key_strict(d[[key]], key, paste("Parquet", year)))
  }
  assert(nrow(d) > 0 && all(d$Ano == year), paste("Ano inconsistente:", path))
  assert(all(d$Trimestre %in% 1:4) && setequal(unique(d$Trimestre), 1:4),
         paste("Ano sem os quatro trimestres:", year))
  assert(all(d$UF %in% UF_CODES), "UF fora do conjunto oficial de 27 unidades.")
  assert(all(all_positive(as.numeric(d[[cfg$weight]]))), "Peso principal nulo, negativo ou ausente.")
  assert(!anyNA(d[[cfg$psu]]) && !anyNA(d[[cfg$stratification]]), "UPA/Estrato ausente.")
  if ("V1016" %in% names(d)) {
    assert(all(d$V1016 == unname(cfg$visits[as.character(year)])),
           paste("Visita interna V1016 nao coincide com visita configurada:", year))
  }
  keys <- c("Ano", "Trimestre", "UF", "UPA", "V1008", "V1014", "V2003")
  assert(!anyNA(d[, ..keys]) && !anyDuplicated(d, by = keys), "Identificador individual duplicado/NA.")
  attr(d, "source_info") <- metadata_file(path)
  d
}
