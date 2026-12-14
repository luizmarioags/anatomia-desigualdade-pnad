#!/usr/bin/env Rscript
# DOWNLOAD DOS MICRODADOS ANUAIS OFICIAIS (ZIPs) DO FTP DO IBGE.
# Auxiliar opcional: voce tambem pode baixar manualmente os 14 ZIPs em
#   https://ftp.ibge.gov.br/Trabalho_e_Rendimento/Pesquisa_Nacional_por_Amostra_de_Domicilios_continua/Anual/Microdados/Visita/
# e salva-los em dados/zip_files/ com os nomes originais.
#
#   Rscript baixar_microdados.R            # todos os anos 2012-2025
#   Rscript baixar_microdados.R 2025       # apenas os anos informados
#
# Visitas fixadas pela monografia (MENCAO IMPORTANTE: nenhum download e feito
# fora desta politica): A1 em 2012-2019 e 2022-2025; A5 em 2020-2021.
# Total aproximado: 2,5 GB. O script NAO extrai os ZIPs; a extracao e feita
# por construir_bases.R com validacao de integridade.
args_full <- commandArgs(trailingOnly = FALSE)
farg <- grep("^--file=", args_full, value = TRUE)
repo <- if (length(farg)) dirname(normalizePath(sub("^--file=", "", farg[1]), mustWork = TRUE)) else getwd()
source(file.path(repo, "config", "config.R"), local = FALSE)
if (!requireNamespace("digest", quietly = TRUE)) stop("Rode antes: Rscript instalar_pacotes.R")

base_url <- "https://ftp.ibge.gov.br/Trabalho_e_Rendimento/Pesquisa_Nacional_por_Amostra_de_Domicilios_continua/Anual/Microdados/Visita"
# Nomes de arquivo conforme as revisoes oficiais utilizadas na monografia.
nomes <- c(
  "2012" = "PNADC_2012_visita1_20250822.zip",
  "2013" = "PNADC_2013_visita1_20250822.zip",
  "2014" = "PNADC_2014_visita1_20250822.zip",
  "2015" = "PNADC_2015_visita1_20251210.zip",
  "2016" = "PNADC_2016_visita1_20250822.zip",
  "2017" = "PNADC_2017_visita1_20250822.zip",
  "2018" = "PNADC_2018_visita1_20250822.zip",
  "2019" = "PNADC_2019_visita1_20250822.zip",
  "2020" = "PNADC_2020_visita5_20250822.zip",
  "2021" = "PNADC_2021_visita5_20250822.zip",
  "2022" = "PNADC_2022_visita1_20250822.zip",
  "2023" = "PNADC_2023_visita1_20250822.zip",
  "2024" = "PNADC_2024_visita1_20251119.zip",
  "2025" = "PNADC_2025_visita1_20260923.zip"
)
args <- commandArgs(trailingOnly = TRUE)
anos <- if (length(args)) {
  a <- suppressWarnings(as.integer(args))
  if (any(is.na(a)) || !all(a %in% config$years)) stop("Informe anos em config$years (2012:2025).")
  unique(a)
} else config$years

dest_dir <- file.path(config$data_root, "zip_files")
dir.create(dest_dir, recursive = TRUE, showWarnings = FALSE)
options(timeout = 3600)
baixar <- function(url, dest) {
  message("Baixando ", basename(url))
  tmp <- paste0(dest, ".partial")
  ok <- tryCatch({ utils::download.file(url, tmp, mode = "wb", quiet = FALSE); TRUE },
                 error = function(e) { message("  FALHA: ", conditionMessage(e)); FALSE })
  if (!ok) { if (file.exists(tmp)) unlink(tmp); return(invisible(FALSE)) }
  if (!file.rename(tmp, dest)) { unlink(tmp); return(invisible(FALSE)) }
  message("  OK: ", dest); invisible(TRUE)
}
sucesso <- c()
for (a in anos) {
  v <- unname(config$visits[as.character(a)])
  stopifnot(v == if (a %in% 2020:2021) 5L else 1L)
  dest <- file.path(dest_dir, nomes[as.character(a)])
  if (file.exists(dest)) { message(sprintf("[%d] ja existe; reutilizando.", a)); sucesso <- c(sucesso, a); next }
  url <- paste(base_url, a, nomes[as.character(a)], sep = "/")
  if (baixar(url, dest)) sucesso <- c(sucesso, a)
}
falha <- setdiff(anos, sucesso)
if (length(falha))
  warning("Download incompleto para: ", paste(falha, collapse = ", "),
          " | Baixe manualmente em ", base_url, " e salve em dados/zip_files/. Verifique eventuais novos nomes de arquivo nas revisoes do IBGE.")
if (!length(falha)) message("Downloads concluidos em: ", dest_dir)
