# Teste focal da auditoria de erros-padrao.
# Pode rodar SEM microdados e SEM reproduzir os 14 anos.
# Execucao: Rscript tests/test_diagnostics.R (auto-localizacao) ou, no console R
# a partir da raiz do projeto:
#   source("tests/test_diagnostics.R")
.args <- commandArgs(trailingOnly = FALSE)
.sf <- grep("^--file=", .args, value = TRUE)
.repo <- if (length(.sf)) {
  dirname(dirname(normalizePath(sub("^--file=", "", .sf[1L]), mustWork = TRUE)))
} else if (file.exists(file.path("R", "00_utility.R"))) {
  getwd()
} else {
  stop("Execute a partir da raiz do repositorio.")
}

source(file.path(.repo, "R", "00_utility.R"), local = FALSE)
source(file.path(.repo, "R", "06_diagnostics.R"), local = FALSE)
stopifnot(requireNamespace("data.table", quietly = TRUE))

# Duas estatisticas: uma com EP/IC calculado e outra sem EP.
demo <- data.table::data.table(
  ano = c(2025L, 2025L),
  perfil = c("figuras", "figuras"),
  renda = c("ETT", "ETT"),
  dominio = c("Brasil", "Brasil"),
  painel = c("Brasil", "Brasil"),
  tipo = c("T", "T"),
  indicador = c("parcela_dentro_pct", "total"),
  valor = c(93.38, 0.51),
  EP = c(0.12, NA_real_),
  IC95_inf = c(93.14, NA_real_),
  IC95_sup = c(93.62, NA_real_),
  n = c(100L, 100L),
  n_UPAs = c(20L, 20L),
  n_efetivo_Kish = c(90, 90),
  status_EP = c("calculado", "nao_identificavel"),
  avisos = c("", "EP_nao_identificavel")
)

cfg_demo <- list(lonely_psu = "fail")
temp_out <- tempfile("diagnostico_taylor_")
dir.create(temp_out, recursive = TRUE)

resumo <- make_ci_diagnostics(demo, cfg_demo, temp_out)
path_aus <- file.path(temp_out, "auditoria", "diagnostico_ep_ausente.csv")
path_res <- file.path(temp_out, "auditoria", "diagnostico_ep_resumo.csv")
stopifnot(file.exists(path_aus), file.exists(path_res))
linhas_aus <- data.table::fread(path_aus)
stopifnot(nrow(linhas_aus) == 1L, linhas_aus$indicador[[1L]] == "total")
stopifnot(sum(resumo$ep_disponivel) == 1L)
stopifnot(sum(resumo$ep_ausente) == 1L)
# A coluna auxiliar ep_ok nao deve vazar para os dados de entrada.
stopifnot(!"ep_ok" %in% names(demo))
unlink(temp_out, recursive = TRUE)
message("TESTE OK: relatorio de EP disponivel/ausente e CSVs produzidos.")
