# Teste de regressao de elegibilidade domiciliar para data.table >= 1.17.
# Reproduz exatamente o caminho de prepare_year(), com dados artificiais.
# Nao precisa de dados PNAD, nao escreve arquivos, nao altera Parquets.

args <- commandArgs(trailingOnly = FALSE)
script_args <- grep("^--file=", args, value = TRUE)
repo <- if (length(script_args)) {
  dirname(dirname(normalizePath(sub("^--file=", "", script_args[1L]), mustWork = TRUE)))
} else if (file.exists("R/02_prepare.R")) {
  getwd()
} else if (file.exists("../R/02_prepare.R")) {
  normalizePath("..", mustWork = TRUE)
} else {
  stop("Execute a partir da raiz do repositorio.")
}

for (script in c("00_utility.R", "02_prepare.R")) {
  source(file.path(repo, "R", script), local = FALSE, encoding = "UTF-8")
}
if (!requireNamespace("data.table", quietly = TRUE)) stop("Instale data.table.")

dt <- data.table::data.table(
  Ano = rep("2025", 4), Trimestre = rep("01", 4), UF = rep("53", 4),
  UPA = rep(123, 4), Estrato = rep(999, 4), V1032 = rep(1, 4),
  V1008 = c(1, 1, 1, 2), V1014 = rep(1, 4),
  V2005 = c(1, 3, 17, 1),
  V2009 = c(30, 12, 25, 40),
  VD4017 = c(800, NA, 300, 600),
  VD4019 = c(1000, NA, 350, 700),
  VD4020 = c(1200, NA, 400, 800),
  VD4022 = c(1100, NA, 420, 790),
  VD5002 = c(600, 600, 300, 700),
  V2010 = c(1, 2, 3, 4), V2007 = c(1, 2, 1, 2),
  VD3004 = c(7, 2, 2, 4), VD4011 = c("01", NA, "09", "05"),
  VD4007 = c(1, NA, 3, 1), V1022 = c(1, 1, 1, 2),
  VD4001 = c(1, NA, 1, 1)
)
defl <- data.table::data.table(Ano = 2025L, Trimestre = 1L, UF = 53L,
                               CO2 = 1, CO2e = 1)
cfg <- list(weight = "V1032")
result <- prepare_year(dt, defl, cfg, 2025L)
prepared <- result$data
stopifnot(is.logical(prepared$elegivel_domicilio))
stopifnot(identical(prepared$elegivel_domicilio, c(TRUE, TRUE, FALSE, TRUE)))
stopifnot(is.na(prepared$EDTPC[3L]))
stopifnot(is.na(prepared$ETRPC[3L]), is.na(prepared$HTRPC[3L]))
stopifnot(all(is.finite(prepared$EDTPC[c(1L, 2L, 4L)])))
stopifnot(all(prepared$ETRPC[c(1L, 2L)] == 600))
stopifnot(all(prepared$HTRPC[c(1L, 2L)] == 500))
stopifnot(prepared$ETRPC[4L] == 800, prepared$HTRPC[4L] == 700)
cat("OK: prepare_year() com elegiveis e inelegiveis. Nenhum arquivo modificado.\n")

# Regressao do bug de V2005 textual (21/11/2026): o Parquet entrega codigos como
# texto "01".."19"; a comparacao direta com inteiros descartava os codigos 01-09
# e restringia a elegibilidade domiciliar a uma subamostra seletiva. Apos
# as_int_code(), texto e numero produzem a MESMA elegibilidade e derivados.
dt_txt <- data.table::copy(dt)
dt_txt[, V2005 := c("01", "03", "17", "10")]
dt_txt[, V2007 := c("1", "2", "1", "2")]
dt_txt[, V2010 := c("1", "2", "3", "4")]
res_txt <- prepare_year(dt_txt, defl, cfg, 2025L)$data
stopifnot(identical(res_txt$elegivel_domicilio, c(TRUE, TRUE, FALSE, TRUE)))
stopifnot(identical(res_txt$sexo, c("Homens", "Mulheres", "Homens", "Mulheres")))
stopifnot(identical(res_txt$raca3, c("Brancos", "Negros", "Brancos", "Negros")))
stopifnot(is.na(res_txt$ETRPC[3L]), !is.na(res_txt$ETRPC[1L]))
stopifnot(identical(res_txt$ocupacao[c(1L, 3L, 4L)],
  c("Dire\u00e7\u00e3o, profiss\u00f5es e t\u00e9cnicos",
    "Agropecu\u00e1ria, of\u00edcios e ocupa\u00e7\u00f5es elementares",
    "Administra\u00e7\u00e3o, servi\u00e7os e opera\u00e7\u00e3o")))
cat("OK: codigos textuais de V2005/VD4011 nao descartam mais categorias.\n")

# Cobertura integral da classificacao ocupacional: cada codigo textual "01".."11"
# mapeia exatamente a categoria analitica esperada (10 e 11 ficam fora).
dt_codes <- dt[rep(seq_len(4L), length.out = 11L)]
dt_codes[, VD4011 := sprintf("%02d", 1:11)]
res_codes <- prepare_year(dt_codes, defl, cfg, 2025L)$data
esperado <- c(
  rep("Dire\u00e7\u00e3o, profiss\u00f5es e t\u00e9cnicos", times = 3L),   # 01 02 03
  rep("Administra\u00e7\u00e3o, servi\u00e7os e opera\u00e7\u00e3o", times = 2L),  # 04 05
  rep("Agropecu\u00e1ria, of\u00edcios e ocupa\u00e7\u00f5es elementares", times = 2L),  # 06 07
  "Administra\u00e7\u00e3o, servi\u00e7os e opera\u00e7\u00e3o",                        # 08
  "Agropecu\u00e1ria, of\u00edcios e ocupa\u00e7\u00f5es elementares",                 # 09
  NA_character_, NA_character_)                                          # 10 11
stopifnot(identical(as.character(res_codes$ocupacao), esperado))
cat("OK: correspondencia integral dos codigos VD4011 (01-11) as tres categorias.\n")
