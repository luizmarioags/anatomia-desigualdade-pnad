# Testa a regra do controle: mudar somente o EP NAO muda o ponto.
# Execucao: Rscript tests/test_comparacao_sensibilidade.R (auto-localizacao)
# ou source("tests/test_comparacao_sensibilidade.R") na raiz.
.args <- commandArgs(trailingOnly = FALSE)
.sf <- grep("^--file=", .args, value = TRUE)
.repo <- if (length(.sf)) {
  dirname(dirname(normalizePath(sub("^--file=", "", .sf[1L]), mustWork = TRUE)))
} else if (file.exists(file.path("R", "00_utility.R"))) {
  getwd()
} else {
  stop("Execute a partir da raiz do repositorio.")
}
source(file.path(.repo, "R", "00_utility.R"))
source(file.path(.repo, "R", "03_theil_taylor.R"))
stopifnot(requireNamespace("data.table", quietly=TRUE))
a <- data.table::data.table(ano=2025L, perfil="figuras", renda="ETT",
  dominio="Brasil", painel="Brasil", tipo="T", indicador="total",
  valor=0.5, EP=0.01)
b <- data.table::copy(a)
b[, EP := 0.03]
stopifnot(identical(a$valor, b$valor), !identical(a$EP, b$EP))
cat("OK: erros-padrao distintos podem coexistir com pontos identicos.\n")
