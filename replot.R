#!/usr/bin/env Rscript
# Regerar apenas os graficos a partir dos CSVs ja estimados.
# Uso no terminal: Rscript replot.R
# Uso no console:  source("replot.R")
args_full <- commandArgs(trailingOnly=FALSE)
farg <- grep("^--file=",args_full,value=TRUE)
repo <- if (length(farg)) dirname(normalizePath(sub("^--file=","",farg[1L]),mustWork=TRUE)) else getwd()
source(file.path(repo,"config","config.R"),local=FALSE)
for (f in c("00_utility.R","01_load_data.R","02_prepare.R","03_theil_taylor.R",
            "04_process.R","05_plots.R","06_diagnostics.R"))
  source(file.path(repo,"R",f),local=FALSE,encoding="UTF-8")
require_packages(c("data.table","ggplot2","ggthemes","patchwork"))
out <- file.path(repo,"outputs")
source_file <- file.path(out,"tabelas","decomposicoes_todos_anos.csv")
assert(file.exists(source_file),paste("CSV consolidado ausente:",source_file,
                                    "| execute primeiro Rscript run.R"))
results <- data.table::fread(source_file,encoding="UTF-8",na.strings=c("NA",""))
make_ci_diagnostics(results,config,out)
make_figures(results,config,out)
log_info("Graficos recriados a partir dos CSVs, sem refazer estimativas nem alterar EPs.")
