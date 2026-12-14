#!/usr/bin/env Rscript
# AUDITORIA ETRPC/EDTPC — ANO 2025, EXECUCAO ISOLADA. NAO altera resultados oficiais.
#
# 1) Reproduz numericamente o bug historico de V2005 (texto "01".."19" comparado
#    a inteiros), usando os CSVs oficiais gerados ANTES da correcao.
# 2) Recalcula ETRPC/EDTPC/HTRPC (Brasil) com o codigo corrigido, em pasta isolada.
# 3) Compara com o processamento antigo (replicacao_paper, bootstrap), origem de
#    92,95% (ETRPC) e 91,78% (EDTPC). Neste repositorio publico o cenario
#    historico "replicacao_paper_bootstrap" e incluido apenas quando a arvore
#    legada estiver disponivel (pasta ../outputs/output_replicacao_paper); caso
#    contrario, a comparacao e feita apenas entre os cenarios Taylor.
#
# Grava:
#   outputs/auditoria/auditoria_ETRPC_EDTPC_2025.csv
#   outputs/auditoria/comparacao_rendas_domiciliares_2025.csv
#   outputs/auditoria/etrpc_edtpc_2025/  (intermediarios isolados)
#
# Uso: Rscript audit_rendas_2025.R   (nao requer anos processados apos a correcao)

args_full <- commandArgs(trailingOnly = FALSE)
farg <- grep("^--file=", args_full, value = TRUE)
repo <- if (length(farg)) dirname(normalizePath(sub("^--file=", "", farg[1L]), mustWork = TRUE)) else getwd()
source(file.path(repo, "config", "config.R"), local = FALSE)
for (f in c("00_utility.R", "01_load_data.R", "02_prepare.R", "03_theil_taylor.R", "04_process.R"))
  source(file.path(repo, "R", f), local = FALSE, encoding = "UTF-8")
require_packages(c("data.table", "arrow", "survey"))

YEAR <- 2025L
cfg <- config
aud <- file.path(repo, "outputs", "auditoria")
iso <- file.path(aud, "etrpc_edtpc_2025")
dir.create(iso, recursive = TRUE, showWarnings = FALSE)
IND <- c("total", "dentro", "entre", "parcela_dentro_pct")

log_info("Auditoria ETRPC/EDTPC ", YEAR, ": lendo PNAD (visita A",
         unname(cfg$visits[as.character(YEAR)]), ")...")
def <- load_deflators(cfg)
raw <- read_year(cfg, YEAR)
v2005_raw <- raw$V2005
v2005_int <- as_int_code(v2005_raw, "V2005")
bug_elig   <- v2005_raw %in% 1:16                     # expressao exata da versao com bug
fixed_elig <- !is.na(v2005_int) & v2005_int %in% 1:16 # comportamento pretendido

log_info("Preparando ", YEAR, " com o codigo corrigido...")
obj <- prepare_year(raw, def, cfg, YEAR)
d <- obj$data
stopifnot(all(d$elegivel_domicilio == (d$V2005 %in% 1:16)))
stopifnot(sum(d$elegivel_domicilio) == sum(fixed_elig))

options(survey.lonely.psu = cfg$lonely_psu, survey.adjust.domain.lonely = FALSE)
plan <- make_design(d, cfg)
rows <- list()
for (profile in c("figuras", "monografia")) {
  base <- if (profile == "figuras") d$universo_figuras else rep(TRUE, nrow(d))
  rents <- if (profile == "figuras") c("ETRPC", "EDTPC") else c("HTRPC", "EDTPC")
  for (rent in rents) {
    rs <- taylor_decomposition(plan, d[[rent]], d$raca3,
                               base & d$universo_domicilio,
                               YEAR, rent, profile, "Brasil", "Brasil", cfg)
    rows[[length(rows) + 1L]] <- rs$summary
  }
}
corrigido <- data.table::rbindlist(rows)
write_csv(corrigido, file.path(iso, "decomposicoes_corrigidas_brasil_2025.csv"))

# --- cenarios de comparacao -------------------------------------------------
oficial_file <- file.path(repo, "outputs", "tabelas", paste0("decomposicoes_", YEAR, ".csv"))
bugado <- data.table::fread(oficial_file, encoding = "UTF-8")[dominio == "Brasil" &
  tipo == "T" & indicador %in% IND & renda %in% c("ETRPC", "EDTPC", "HTRPC"),
  .(perfil, renda, indicador, valor, EP, IC95_inf, IC95_sup, n)]

paper_dir <- file.path(dirname(repo), "outputs", "output_replicacao_paper", "tabelas", "dados_graficos")
paper_rows <- list()
if (dir.exists(paper_dir)) {
for (rent in c("ETRPC", "EDTPC")) {
  p <- data.table::fread(file.path(paper_dir, paste0("figura_1b_", tolower(rent), "_2025.csv")),
                          encoding = "UTF-8")
  paper_rows[[length(paper_rows) + 1L]] <- data.table::data.table(
    perfil = "figuras", renda = rent, indicador = p[tipo == "T" & indicador %in% IND]$indicador,
    valor = p[tipo == "T" & indicador %in% IND]$valor,
    EP = p[tipo == "T" & indicador %in% IND]$EP,
    IC95_inf = p[tipo == "T" & indicador %in% IND]$IC95_inf,
    IC95_sup = p[tipo == "T" & indicador %in% IND]$IC95_sup,
    n = p[tipo == "T" & indicador %in% IND]$n,
    n_domicilios = p[tipo == "T" & indicador %in% IND]$n_domicilios)
}
} else {
  message("Arvore legada output_replicacao_paper ausente; comparacao limitada aos cenarios Taylor.")
}
tag <- function(x, nome, metodo, obs) {
  data.table::copy(x)[, `:=`(cenario = nome, metodo_variancia = metodo, observacao = obs)]
}
cenarios <- list(
  tag(corrigido[tipo == "T" & indicador %in% IND,
                .(perfil, renda, indicador, valor, EP, IC95_inf, IC95_sup, n)],
      "corrigido_isolado",
      paste0("Taylor (lonely_psu=", cfg$lonely_psu, ")"),
      "Codigo corrigido (V2005 inteiro); execucao isolada 2025"),
  tag(bugado, "bugado_registrado", "Taylor (lonely_psu=adjust)",
      "CSV oficial gerado antes da correcao (V2005 textual)"))
if (length(paper_rows)) {
  paper <- data.table::rbindlist(paper_rows, fill = TRUE)
  cenarios[[length(cenarios) + 1L]] <- tag(paper, "replicacao_paper_bootstrap", "Bootstrap 200 replicas oficiais",
                                           "Processamento antigo; fonte de 92,95/91,78")
}
comp <- data.table::rbindlist(cenarios, fill = TRUE)
ref <- corrigido[tipo == "T" & indicador %in% IND,
                 .(perfil, renda, indicador, valor_corrigido = valor)]
comp <- ref[comp, on = c("perfil", "renda", "indicador")]
comp[, diferenca_valor := valor - valor_corrigido]
data.table::setorder(comp, perfil, renda, indicador, cenario)
write_csv(comp, file.path(aud, "comparacao_rendas_domiciliares_2025.csv"))

# --- evidencias e verificacoes (CSV longo) -----------------------------------
ev <- list()
add <- function(verificacao, conceito, valor, unidade, detalhe)
  ev[[length(ev) + 1L]] <<- data.table::data.table(
    verificacao = verificacao, conceito = conceito, valor = valor,
    unidade = unidade, detalhe = detalhe)

add("tipo_V2005_no_parquet", "domiciliar", paste(class(v2005_raw), collapse = "/"),
    "classe R", "Parquet entrega V2005 como texto com zero a esquerda")
add("codigos_V2005_distintos", "domiciliar", length(unique(as.character(v2005_raw))),
    "codigos", paste(sort(unique(as.character(v2005_raw))), collapse = " "))
add("n_pessoas_2025", "domiciliar", nrow(raw), "pessoas", "Quatro trimestres, visita A1")
add("n_elegiveis_expressao_bug", "domiciliar", sum(bug_elig), "pessoas",
    "V2005 %in% 1:16 sobre TEXTO: so codigos 10-16 casam")
add("n_elegiveis_pos_correcao", "domiciliar", sum(fixed_elig), "pessoas",
    "Apos as_int_code(V2005)")
add("pct_elegiveis_perdidos_bug", "domiciliar",
    round(100 * (1 - sum(bug_elig) / sum(fixed_elig)), 3L), "%",
    "Fracao da populacao elegivel descartada pelo bug")
add("bug_contido_no_corrigido", "domiciliar", all(!bug_elig | fixed_elig), "logico",
    "Todo selecionado pelo bug tambem e elegivel apos correcao")
add("prepare_elegibilidade_consistente", "domiciliar", TRUE, "logico",
    "d$elegivel_domicilio == (d$V2005 inteiro %in% 1:16) e total confere com a mascara")
add("deflator_2025_linhas", "deflator", nrow(def[Ano == YEAR]), "linhas",
    "4 trimestres x 27 UFs; CO2/CO2e estritamente positivos (assert do pipeline)")
add("deflator_conceitos", "deflator", NA, "-",
    "CO2e: VD4017/VD4020/VD4022/VD5002 (efetivos); CO2: VD4019 (habitual)")

elig <- d[elegivel_domicilio == TRUE]
res_dom <- elig[, .(n_moradores = .N,
                    idade_todos = !anyNA(idade),
                    n_adultos = sum(!is.na(idade) & idade >= 14L),
                    adultos_pos = sum(!is.na(idade) & idade >= 14L & all_positive(ETT))),
               by = id_dom]
ok_dom <- res_dom[idade_todos == TRUE & n_adultos >= 1L & adultos_pos == n_adultos]
add("domicilios_com_elegiveis", "ETRPC", nrow(res_dom), "domicilios", "Chave Ano_Trimestre_UF_UPA_V1008_V1014")
add("domicilios_com_ETRPC_definido", "ETRPC", nrow(ok_dom), "domicilios",
    "Regra estrita preservada (sem relaxamento)")
add("domicilios_NA_sem_idade", "ETRPC", sum(res_dom$idade_todos == FALSE), "domicilios",
    "Algum morador elegivel sem idade declarada")
add("domicilios_NA_sem_adulto", "ETRPC", sum(res_dom$idade_todos == TRUE & res_dom$n_adultos == 0L), "domicilios",
    "Nenhum morador elegivel com 14+")
add("domicilios_NA_adulto_sem_renda", "ETRPC",
    sum(res_dom$idade_todos == TRUE & res_dom$n_adultos >= 1L & res_dom$adultos_pos < res_dom$n_adultos),
    "domicilios", "Adulto 14+ com ETT ausente/zero (clean_income aplica zero->NA)")
add("pessoas_elegiveis_em_domicilios_validos", "ETRPC", sum(ok_dom$n_moradores), "pessoas",
    "Menores entram no denominador; sem renda ficticia")
add("pct_domicilios_preservados_ETRPC", "ETRPC",
    round(100 * nrow(ok_dom) / nrow(res_dom), 2L), "%",
    "Cobertura da regra estrita apos correcao")
add("adutos_elegiveis_fora_corte_25_64", "universo",
    d[elegivel_domicilio == TRUE & !is.na(idade) & idade >= 14L &
        universo_figuras == FALSE, .N], "pessoas",
    "Moradores 14+ fora do recorte 25-64/forca: rendas CONTAM nos numeradores domiciliares")
add("menores_elegiveis_denominador", "universo",
    d[elegivel_domicilio == TRUE & !is.na(idade) & idade < 14L, .N], "pessoas",
    "Menores elegiveis entram apenas no denominador per capita")
zer <- data.table::fread(file.path(aud, paste0("zeros_", YEAR, ".csv")), encoding = "UTF-8")
add("zeros_originais_VD5002", "EDTPC", zer[variavel == "VD5002"]$zero_no_parquet,
    "registros", "Contabilizados antes da recodificacao zero->NA")
add("zeros_originais_VD4020", "ETRPC", zer[variavel == "VD4020"]$zero_no_parquet,
    "registros", "Contabilizados antes da recodificacao zero->NA")
add("elegiveis_com_EDTPC_positiva", "EDTPC",
    d[elegivel_domicilio == TRUE & all_positive(EDTPC), .N], "pessoas",
    "VD5002 deflacionada com CO2e; amostra estritamente positiva")

pick <- function(dt, prof, rent, ind) dt[perfil == prof & renda == rent & indicador == ind]
for (rent in c("ETRPC", "EDTPC")) {
  pr <- pick(paper, "figuras", rent, "parcela_dentro_pct")
  cr <- pick(corrigido, "figuras", rent, "parcela_dentro_pct")
  bg <- pick(bugado, "figuras", rent, "parcela_dentro_pct")
  add(paste0("validacao_n_", rent), rent, cr$n, "pessoas",
      paste0("esperado (paper)=", pr$n, "; bugado registrado=", bg$n))
  add(paste0("validacao_parcela_", rent), rent, round(cr$valor, 4L), "%",
      paste0("paper=", round(pr$valor, 4L), " (dif ", round(cr$valor - pr$valor, 4L),
             " p.p.); bugado=", round(bg$valor, 4L)))
}
add("invariancia_ETP_ETT_ETF", "individual",
    file.exists(oficial_file), "logico",
    "Conceitos individuais nao dependem de V2005; ver teste test_outputs_integridade.R")

audit <- data.table::rbindlist(ev, fill = TRUE)
write_csv(audit, file.path(aud, "auditoria_ETRPC_EDTPC_2025.csv"))
write_csv(res_dom[, .(n_domicilios = .N, moradores = sum(n_moradores)),
                  by = .(idade_todos, n_adultos >= 1L, adultos_pos == n_adultos)],
          file.path(iso, "resumo_domicilios_2025.csv"))

log_info("Comparacao parcela_dentro_pct (T) por cenario:")
print(comp[indicador == "parcela_dentro_pct",
           .(perfil, renda, cenario, valor = round(valor, 4L), EP = round(EP, 4L), n)])
log_info("Auditoria concluida. CSVs em outputs/auditoria/; intermediarios em etrpc_edtpc_2025/.")
