#!/usr/bin/env Rscript
# DIAGNOSTICO DO DESENHO PNAD (2025), SEM MODIFICAR RESULTADOS OFICIAIS.
# Lê apenas PNADC_2025_A1.parquet e deflatores, aplica a mesma preparacao do run.R.
# Produz contagem de UPAs por estrato e compara a variancia ETT/Brasil/2025
# no modo estrito 'fail' com a alternativa de sensibilidade 'adjust'.
# NAO substitui a metodologia escolhida, nao escreve em outputs/tabelas.
args_full <- commandArgs(trailingOnly = FALSE)
farg <- grep("^--file=", args_full, value = TRUE)
repo <- if (length(farg)) dirname(normalizePath(sub("^--file=", "", farg[1L]), mustWork = TRUE)) else getwd()
source(file.path(repo, "config", "config.R"), local = FALSE)
for (f in c("00_utility.R", "01_load_data.R", "02_prepare.R", "03_theil_taylor.R"))
  source(file.path(repo, "R", f), local = FALSE, encoding = "UTF-8")
require_packages(c("data.table", "arrow", "survey"))
out <- file.path(repo, "outputs", "auditoria")
dir.create(out, recursive = TRUE, showWarnings = FALSE)

audit_design <- function() {
  # Restaurar as opcoes globais apos a comparacao.
  old <- options(survey.lonely.psu = "fail", survey.adjust.domain.lonely = FALSE)
  on.exit(options(old), add = TRUE)
  yr <- 2025L
  log_info("DIAGNOSTICO: lendo PNADC_2025_A1 sem alterar Parquet...")
  raw <- read_year(config, yr)
  d <- prepare_year(raw, load_deflators(config), config, yr)$data
  st <- config$stratification
  pu <- config$psu
  assert_columns(d, c(st, pu), "Desenho PNAD")
  estratos <- d[, .(upas = data.table::uniqueN(get(pu)), pessoas = .N), by = st]
  write_csv(estratos, file.path(out, "investigacao_UPAs_por_estrato_2025.csv"))
  log_info("Estratos totais=", nrow(estratos), "; estratos com 1 UPA=", sum(estratos$upas == 1L),
           "; estratos com menos de 2 UPAs=", sum(estratos$upas < 2L))
  # Cobertura ocupacional no dominio efetivo das figuras (versus toda a base).
  elig <- d$universo_figuras & all_positive(d$ETT)
  cod <- d[elig == TRUE, .(n = .N), by = .(VD4011, VD4011_cod, ocupacao)]
  data.table::setorder(cod, -n)
  write_csv(cod, file.path(out, "investigacao_ocupacao_elegiveis_2025.csv"))
  log_info("Elegiveis 25-64 + forca + ETT positiva=", sum(elig),
           "; com grupo ocupacional=", sum(elig & !is.na(d$ocupacao)))
  good <- elig & !is.na(d$raca3)
  psu_domain <- d[good, .(UPAs_com_entrevistados = data.table::uniqueN(get(pu))), by = st]
  data.table::setnames(psu_domain, st, "estrato")
  data.table::setnames(estratos, st, "estrato")
  status <- merge(estratos, psu_domain, by = "estrato", all.x = TRUE)
  status[is.na(UPAs_com_entrevistados), UPAs_com_entrevistados := 0L]
  write_csv(status, file.path(out, "investigacao_UPAs_ativas_ETT_2025.csv"))
  plan <- make_design(d, config)
  rows <- list()
  for (method in c("fail", "adjust")) {
    options(survey.lonely.psu = method, survey.adjust.domain.lonely = FALSE)
    # Este resultado de sensibilidade NAO sera propagado aos CSVs originais.
    z <- tryCatch(taylor_decomposition(plan, d$ETT, d$raca3,
       d$universo_figuras & d$universo_trabalho,
       year = yr, rent = "ETT", profile = "figuras",
       domain_type = "Brasil", domain_name = "Brasil", cfg = config),
       error = function(e) e)
    if (inherits(z, "error")) {
      rows[[method]] <- data.table::data.table(metodo_lonely = method,
        tipo = "T", indicador = "parcela_dentro_pct", valor = NA_real_,
        EP = NA_real_, avisos = paste("erro:", conditionMessage(z)))
    } else {
      zz <- data.table::copy(z$summary[tipo == "T" & indicador == "parcela_dentro_pct",
                        .(tipo, indicador, valor, EP, avisos)])
      zz[, metodo_lonely := method]
      rows[[method]] <- zz
    }
  }
  comparison <- data.table::rbindlist(rows, fill = TRUE)
  write_csv(comparison, file.path(out, "investigacao_sensibilidade_lonely_2025.csv"))
  print(comparison)
  cat("\nNAO adote 'adjust' apenas porque produz um EP; justifique e documente a hipotese.\n")
  invisible(comparison)
}
audit_design()
