#!/usr/bin/env Rscript
# SIMULACAO/ANALISE DE SENSIBILIDADE - ESTRATOS COM UMA UPA (LONELY PSU)
# ------------------------------------------------------------------------
# Executar no TERMINAL, na raiz do projeto:
#   Rscript run_sensibilidade_lonely.R adjust 2025
#   Rscript run_sensibilidade_lonely.R average 2025
#   Rscript run_sensibilidade_lonely.R adjust
#
# Executar no console R (todos os anos, metodo adjust):
#   source("run_sensibilidade_lonely.R")
#
# Esta rotina NUNCA escreve na pasta outputs/tabelas do processamento principal.
# Os resultados ficam em outputs/sensibilidade_lonely/<metodo>/.
# Antes de usar uma alternativa na monografia, verificar se os estratos com uma
# UPA sao unidades de certeza / autorepresentativas e justificar a alternativa.

full <- commandArgs(trailingOnly = FALSE)
script_arg <- grep("^--file=", full, value = TRUE)
repo <- if (length(script_arg)) {
  dirname(normalizePath(sub("^--file=", "", script_arg[1L]), mustWork = TRUE))
} else getwd()

source(file.path(repo, "config", "config.R"), local = FALSE)
for (file in c("00_utility.R", "01_load_data.R", "02_prepare.R",
               "03_theil_taylor.R", "04_process.R", "06_diagnostics.R")) {
  source(file.path(repo, "R", file), local = FALSE, encoding = "UTF-8")
}
require_packages(c("survey", "arrow", "data.table"))

args <- commandArgs(trailingOnly = TRUE)
method <- if (length(args) >= 1L) args[1L] else "adjust"
if (!method %in% c("adjust", "average", "fail")) {
  stop("Metodo invalido. Use adjust, average ou fail.", call. = FALSE)
}
requested <- if (length(args) > 1L) suppressWarnings(as.integer(args[-1L])) else config$years
if (!length(requested) || anyNA(requested) || !all(requested %in% config$years)) {
  stop("Anos invalidos. Use apenas anos de config$years.", call. = FALSE)
}
requested <- unique(requested)

# IMPORTANTE: alteracao temporaria somente na lista config desta sessao.
# Nunca sobrescreve config/config.R, outputs/tabelas ou arquivos Parquet.
config$lonely_psu <- method
config$years <- requested
out <- file.path(repo, "outputs", "sensibilidade_lonely", method)
dir.create(out, showWarnings = FALSE, recursive = TRUE)

log_info("SENSIBILIDADE (NAO OFICIAL): lonely_psu=", method,
         "; anos=", paste(requested, collapse = ", "))
log_info("Destino isolado: ", out)
if (isTRUE(config$run_tests_first)) {
  # O teste sintetico e independente da PNAD e deve passar nos tres modos.
  log_info("Testes sinteticos: modo lonely_psu=", config$lonely_psu)
  source(file.path(repo, "tests", "run_synthetic_tests.R"), local = TRUE)
}

results_year <- list()
for (yr in requested) {
  results_year[[as.character(yr)]] <- run_year(yr, config, out)
  gc(verbose = FALSE)
}
results <- data.table::rbindlist(results_year, fill = TRUE)
write_csv(results, file.path(out, "tabelas", "decomposicoes_todos_anos.csv"))
make_ci_diagnostics(results, config, out)

# -------------------------------------------------------------------------
# AUDITORIA REPRODUZIVEL: dois controles, com finalidades DIFERENTES.
# A) CSV principal legado: registro de diferencas, SEM impor igualdade.
#    Ele pode ter sido gerado com versao anterior dos scripts (rendas,
#    classificacoes, filtros). Se for diferente, INVESTIGAR; nao atribuir
#    automaticamente a diferenca ao tratamento da PSU unica.
# B) Ajuste x media: igualdade EXIGIDA dos pontuais quando os dois cenarios
#    sao executados com a MESMA versao dos scripts e MESMOS anos.
#    Alterar survey.lonely.psu so pode alterar a VARIANCIA, nunca o ponto.
# -------------------------------------------------------------------------
keys <- c("ano", "perfil", "renda", "dominio", "painel", "tipo", "indicador")
check_unique <- function(x, label) {
  missing <- setdiff(c(keys, "valor", "EP"), names(x))
  if (length(missing)) stop(label, ": colunas ausentes: ",
                            paste(missing, collapse=", "), call.=FALSE)
  if (anyDuplicated(x[, ..keys])) {
    stop(label, ": chaves repetidas. Conferir combinacoes ano/perfil/renda/",
         "dominio/painel/tipo/indicador.", call.=FALSE)
  }
  invisible(TRUE)
}
check_unique(results, "Sensibilidade atual")

# Guardar a identidade EXATA dos scripts que geraram a rodada, permitindo
# identificar se dois cenarios sao realmente comparaveis entre si.
source_files <- c("config/config.R", "run_sensibilidade_lonely.R",
                  file.path("R", sprintf("%02d_%s.R", 0:4,
                    c("utility", "load_data", "prepare", "theil_taylor", "process"))))
# Evita depender de nomes fixos adicionais ou de figuras que nao alteram pontos.
source_paths <- file.path(repo, source_files)
if (!all(file.exists(source_paths))) {
  stop("Nao foi possivel identificar todos os scripts para registrar sua versao.", call.=FALSE)
}
manifest <- data.table::data.table(
  arquivo = source_files,
  md5 = unname(tools::md5sum(source_paths))
)
write_csv(manifest, file.path(out, "auditoria", "manifest_codigo.csv"))
write_csv(data.table::data.table(
  metodo_lonely = method,
  anos = paste(sort(unique(requested)), collapse = ";"),
  gerado_em = format(Sys.time(), "%Y-%m-%d %H:%M:%S %z"),
  observacao = "Inferencia via Taylor; dados e codigo identificados por manifest_codigo.csv"
), file.path(out, "auditoria", "metadados_rodada.csv"))

# A) Comparacao historica DESCRITIVA com o processamento principal.
reference <- file.path(repo, "outputs", "tabelas", "decomposicoes_todos_anos.csv")
if (file.exists(reference)) {
  old <- data.table::fread(reference, encoding="UTF-8", na.strings=c("NA", ""))
  check_unique(old, "CSV principal historico")
  historic <- merge(
    old[, c(keys,"valor","EP"), with=FALSE],
    results[, c(keys,"valor","EP"), with=FALSE],
    by=keys, suffixes=c("_original","_sensibilidade"), all=FALSE
  )
  historic[, diferenca_valor := valor_sensibilidade - valor_original]
  historic[, diferenca_EP := EP_sensibilidade - EP_original]
  historic[, divergencia_pontual :=
    (is.finite(diferenca_valor) & abs(diferenca_valor)>1e-7) |
    (is.na(valor_original) != is.na(valor_sensibilidade))]
  data.table::setorder(historic, -divergencia_pontual, perfil, renda, dominio)
  write_csv(historic, file.path(out,"auditoria", "comparacao_com_processamento_principal.csv"))
  hist_summary <- historic[, .(
    comparadas=.N,
    divergentes=sum(divergencia_pontual),
    maior_diferenca_absoluta=if (any(is.finite(diferenca_valor)))
      max(abs(diferenca_valor[is.finite(diferenca_valor)])) else NA_real_
  ), by=.(perfil, renda, dominio)]
  data.table::setorder(hist_summary, -divergentes)
  write_csv(hist_summary, file.path(out,"auditoria", "resumo_diferencas_historicas.csv"))
  n_bad <- sum(historic$divergencia_pontual)
  if (n_bad) {
    log_info("AUDITORIA: ", n_bad, " de ", nrow(historic),
      " pontuais diferem do CSV principal (possivelmente OUTRA VERSAO do preparo).")
    log_info("Nao se atribuem essas diferencas ao metodo lonely_psu; ",
      "ver resumo_diferencas_historicas.csv e auditoria completa.")
    print(utils::head(hist_summary[divergentes>0], 8L))
  } else {
    log_info("Todos os ", nrow(historic), " pontos em comum coincidem com o CSV principal.")
  }
} else {
  log_info("CSV principal nao encontrado; comparacao historica nao realizada.")
}

# B) Comparacao CONTROLADA entre adjust e average, somente se a outra
# rodada tiver usado os MESMOS arquivos fonte. Nao compara CSVs de versoes
# de codigo diferentes ou de anos nao equivalentes.
if (method %in% c("adjust", "average")) {
  other_method <- if (method=="adjust") "average" else "adjust"
  other_root <- file.path(repo, "outputs", "sensibilidade_lonely", other_method)
  other_csv <- file.path(other_root, "tabelas", "decomposicoes_todos_anos.csv")
  other_manifest <- file.path(other_root, "auditoria", "manifest_codigo.csv")
  if (file.exists(other_csv) && file.exists(other_manifest)) {
    old_manifest <- data.table::fread(other_manifest, encoding="UTF-8")
    same_code <- setequal(paste(manifest$arquivo,manifest$md5),
                          paste(old_manifest$arquivo,old_manifest$md5))
    if (!same_code) {
      log_info("ATENCAO: adjust e average vieram de VERSOES de codigo diferentes.")
      log_info("Refaca ambos os cenarios com esta versao antes de comparar EPs.")
    } else {
      other <- data.table::fread(other_csv, encoding="UTF-8",na.strings=c("NA",""))
      check_unique(other, paste("Cenario", other_method))
      same_years <- setequal(unique(as.integer(other$ano)), as.integer(requested))
      if (!same_years) {
        log_info("ATENCAO: adjust e average tem conjuntos de anos diferentes. ",
                 "Refaca ambos com os mesmos anos para auditoria estrita.")
      } else {
        a <- merge(results[, c(keys,"valor","EP"), with=FALSE],
                   other[, c(keys,"valor","EP"), with=FALSE],
                   by=keys, suffixes=c(paste0("_",method),paste0("_",other_method)),
                   all=TRUE)
        # Se um indicador existir em um metodo e nao no outro, tambem e falha.
        v1 <- a[[paste0("valor_",method)]]
        v2 <- a[[paste0("valor_",other_method)]]
        a[, diferenca_pontual := v1-v2]
        a[, divergencia_pontual := xor(is.na(v1),is.na(v2)) |
          (is.finite(v1) & is.finite(v2) & abs(v1-v2)>1e-8)]
        a[, diferenca_EP := get(paste0("EP_",method)) -
                           get(paste0("EP_",other_method))]
        comp_file <- file.path(repo, "outputs", "sensibilidade_lonely",
                               "comparacao_adjust_average.csv")
        write_csv(a, comp_file)
        if (nrow(a)!=nrow(results) || nrow(a)!=nrow(other) ||
            any(a$divergencia_pontual)) {
          stop("ERRO REAL: pontos de adjust e average divergiram com mesmo codigo/anos. ",
               "Conferir outputs/sensibilidade_lonely/comparacao_adjust_average.csv",
               call.=FALSE)
        }
        log_info("CONTROLE APROVADO: adjust e average produziram ", nrow(a),
                 " estimativas pontuais identicas (tolerancia 1e-8).")
        log_info("Diferencas dos EPs: ver comparacao_adjust_average.csv")
      }
    }
  } else {
    log_info("Comparacao adjust x average sera realizada quando o OUTRO ",
             "cenario for executado com este codigo. Nenhuma variancia e imputada.")
  }
}

# Resumo da disponibilidade: cada linha e um conjunto de 10 estatisticas
# (T/L e cinco indicadores). Nunca imputar EP ausente.
results[, ep_valido := is.finite(EP)]
resume <- results[, .(n_estimativas=.N,
                      EP_disponiveis=sum(ep_valido),
                      EP_ausentes=sum(!ep_valido)),
                  by=.(ano, perfil, renda, dominio)]
resume[, percentual_EP := 100*EP_disponiveis/n_estimativas]
write_csv(resume, file.path(out,"auditoria", "resumo_sensibilidade_EP.csv"))
print(resume[ano==max(requested) & perfil=="figuras" & renda=="ETT"])
log_info("SENSIBILIDADE finalizada. CSV principal NAO foi alterado.")
