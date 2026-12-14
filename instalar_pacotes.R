#!/usr/bin/env Rscript
# INSTALACAO EXPLICITA DAS DEPENDENCIAS. Nada e instalado automaticamente em
# nenhuma outra execucao; rode este script uma unica vez por ambiente.
#
#   Rscript instalar_pacotes.R
#
# Motor analitico : data.table, arrow, survey, readxl, ggplot2, ggthemes,
#                   patchwork, svglite (SVG), sf + geobr (mapas; geobr pode
#                   exigir internet na primeira execucao para baixar a malha).
# Construcao das  : PNADcIBGE (leitor oficial), readr (diagnostico de parsing),
# bases            digest (sha256), arrow.
pkgs <- c("data.table", "arrow", "survey", "readxl", "ggplot2", "ggthemes",
          "patchwork", "svglite", "sf", "geobr", "PNADcIBGE", "readr", "digest")
options(repos = c(CRAN = "https://cloud.r-project.org"), timeout = 600)
ausentes <- setdiff(pkgs, rownames(installed.packages()))
if (length(ausentes)) {
  message("Instalando: ", paste(ausentes, collapse = ", "))
  install.packages(ausentes)
}
faltando <- setdiff(pkgs, rownames(installed.packages()))
if (length(faltando)) stop("Falha na instalacao de: ", paste(faltando, collapse = ", "))
cat("Pacotes disponiveis:\n")
ip <- installed.packages()[pkgs, c("Package", "Version"), drop = FALSE]
print(ip[!is.na(ip[, 1]), ])
