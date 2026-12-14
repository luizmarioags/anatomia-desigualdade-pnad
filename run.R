#!/usr/bin/env Rscript
# EXECUCAO REPRODUTIVEL. Uso: Rscript run.R [2025] ou Rscript run.R
# Nao muda o diretorio de trabalho e nao altera os parquets originais.
args_full <- commandArgs(trailingOnly=FALSE)
farg <- grep("^--file=",args_full,value=TRUE)
repo <- if (length(farg)) dirname(normalizePath(sub("^--file=","",farg[1L]),mustWork=TRUE)) else getwd()
source(file.path(repo,"config","config.R"),local=FALSE)
for (f in c("00_utility.R","01_load_data.R","02_prepare.R","03_theil_taylor.R","04_process.R","05_plots.R","06_diagnostics.R"))
  source(file.path(repo,"R",f),local=FALSE,encoding="UTF-8")
args <- commandArgs(trailingOnly=TRUE)
if (length(args)) {
  requested <- suppressWarnings(as.integer(args))
  assert(all(!is.na(requested) & requested %in% config$years),"Informe anos presentes em config$years.")
  config$years <- unique(requested)
}
require_packages(c("data.table","arrow","survey"))
if (config$run_tests_first) source(file.path(repo,"tests","run_synthetic_tests.R"),local=TRUE)
out <- file.path(repo,"outputs")
dir.create(out,showWarnings=FALSE,recursive=TRUE)
all <- list()
for (year in config$years) {
  all[[as.character(year)]] <- run_year(year,config,out)
  gc(verbose=FALSE)
}
results <- data.table::rbindlist(all,fill=TRUE)
write_csv(results,file.path(out,"tabelas","decomposicoes_todos_anos.csv"))
# A auditoria registra TODAS as ausencias de EP antes da geracao de figuras.
make_ci_diagnostics(results,config,out)
# Figuras originais sao apenas REFERENCIAS visuais, nao dados prontos da nova estimacao.
# O modo parcial (somente 2025) gera apenas os graficos compativeis com os anos existentes.
make_figures(results,config,out)
log_info("Processamento finalizado. Novos resultados:",normalizePath(out,winslash="/"))
