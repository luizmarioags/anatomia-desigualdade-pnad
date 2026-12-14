#!/usr/bin/env Rscript
# DIAGNOSTICO SEM REPROCESSAR OS PARQUETS.
# Objetivo: descobrir EXATAMENTE quais variancias nao foram estimadas,
# suas mensagens de erro e a cobertura da classificacao ocupacional.
# Este script NAO altera CSVs de estimativas nem substitui EPs ausentes.
# Executar no console R: source("diagnostico_rapido.R")
args_full <- commandArgs(trailingOnly = FALSE)
farg <- grep("^--file=", args_full, value = TRUE)
repo <- if (length(farg)) dirname(normalizePath(sub("^--file=", "", farg[1L]), mustWork = TRUE)) else getwd()
source(file.path(repo, "R", "00_utility.R"), local = FALSE)
require_packages("data.table")
audit <- file.path(repo, "outputs", "auditoria")
input <- file.path(repo, "outputs", "tabelas", "decomposicoes_todos_anos.csv")
stopifnot(file.exists(input))
dir.create(audit, recursive = TRUE, showWarnings = FALSE)
d <- data.table::fread(input, na.strings = c("NA", ""))
required <- c("ano", "perfil", "renda", "dominio", "painel", "tipo", "indicador",
              "valor", "EP", "IC95_inf", "IC95_sup", "status_EP", "avisos")
assert_columns(d, required, "decomposicoes_todos_anos.csv")
d[, sem_ep := !is.finite(EP) | !is.finite(IC95_inf) | !is.finite(IC95_sup)]

# Identificar ANOS E CONCEITOS, NAO apenas o total de casos com NA.
resumo <- d[, .(n_estatisticas = .N, n_sem_ep = sum(sem_ep),
                pct_sem_ep = round(100 * mean(sem_ep), 2)),
            by = .(ano, perfil, renda, dominio, tipo)]
data.table::setorder(resumo, -n_sem_ep, ano)
write_csv(resumo, file.path(audit, "investigacao_ep_por_ano.csv"))

# Campo 'avisos' foi escrito na execucao original pelo motor Taylor.
# Agrupar mensagens ORIGINAIS, nao inferir a causa de NA genericamente.
causas <- d[sem_ep == TRUE,
            .(n_estatisticas = .N),
            by = .(ano, perfil, renda, dominio, avisos, status_EP)]
data.table::setorder(causas, -n_estatisticas)
write_csv(causas, file.path(audit, "investigacao_ep_por_aviso.csv"))

alvo <- d[ano == 2025 & perfil == "figuras" & dominio == "Brasil" &
          painel == "Brasil" & renda == "ETT"]
write_csv(alvo, file.path(audit, "investigacao_ETT_Brasil_2025.csv"))

# Auditar a classificacao em 2025 a partir do CSV emitido por run_year().
ocup_path <- file.path(audit, "ocupacoes_codigos_2025.csv")
if (file.exists(ocup_path)) {
  ocup <- data.table::fread(ocup_path, na.strings = c("NA", ""))
  assert_columns(ocup, c("VD4011", "VD4011_cod", "ocupacao", "n"), ocup_path)
  grupos <- ocup[, .(n = sum(n)), by = .(ocupacao)]
  data.table::setorder(grupos, -n)
  write_csv(grupos, file.path(audit, "investigacao_ocupacao_cobertura_2025.csv"))
  data.table::setorder(ocup, -n)
  write_csv(ocup, file.path(audit, "investigacao_ocupacao_codigos_2025.csv"))
} else {
  log_info("AVISO: falta ocupacoes_codigos_2025.csv; execute run.R 2025 no terminal.")
}

coverage_path <- file.path(audit, "cobertura_2025.csv")
if (file.exists(coverage_path)) {
  cov <- data.table::fread(coverage_path, na.strings = c("NA", ""))
  relevant <- cov[perfil == "figuras" & renda == "ETT" &
                    dominio %in% c("ocupacao", "superior", "Brasil")]
  write_csv(relevant, file.path(audit, "investigacao_dominios_2025.csv"))
}

cat("\n=========== DIAGNOSTICO DO PROCESSAMENTO ===========\n")
print(utils::head(resumo, 22L))
cat("\n-- AVISOS MAIS FREQUENTES, SEM EP --\n")
print(utils::head(causas, 18L))
cat("\n-- ALVO CENTRAL ETT/BRASIL/2025 --\n")
print(alvo[, .(tipo, indicador, valor, EP, status_EP, avisos)])
if (exists("grupos", inherits = FALSE)) {
  cat("\n-- COBERTURA OCUPACIONAL (TOTAL NA BASE, NAO APENAS ELEGIVEIS) --\n")
  print(grupos)
  cat("\n-- 12 CODIGOS MAIS FREQUENTES NA BASE --\n")
  print(utils::head(ocup[, .(VD4011, VD4011_cod, ocupacao, n)], 12L))
}
cat("\nArquivos investigacao_*.csv gravados em: ", audit, "\n", sep = "")
cat("ATENCAO: nenhum EP foi imputado e nenhum resultado foi reestimado.\n")
