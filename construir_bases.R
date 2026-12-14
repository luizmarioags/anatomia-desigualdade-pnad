#!/usr/bin/env Rscript
# ETAPA 1 DO PIPELINE DA MONOGRAFIA: CONSTRUCAO DAS BASES ANUAIS EM PARQUET.
#
#   ZIP oficial do IBGE  ->  TXT extraido  ->  PNADC_YYYY_AX.parquet (nominal,
#   com flags flag_zero_original_<VAR> e rendas zero/negativas -> NA), mais
#   auditorias de recodificacao e validacao de cada base.
#
# Adaptado de R/pipeline_desigualdade_novo_v1 (modulos 01-04) do projeto de
# pesquisa; as regras metodologicas sao as mesmas da monografia:
#   - Visitas fixadas: A1 em 2012-2019 e 2022-2025; A5 em 2020-2021 (sem busca
#     de visitas alternativas);
#   - Parsing integral com PNADcIBGE::read_pnadc usando o input card oficial
#     de cada ano/visita (dados/docs/inputs);
#   - Toda variavel monetaria documentada em reais no dicionario oficial
#     (dados/docs/dics) e recodificada zero/negativo/nao-finito -> NA, com
#     flag de zero original; nada e imputado como zero;
#   - A base gravada e NOMINAL (deflator_aplicado=FALSE). A deflacao CO2/CO2e
#     ocorre uma unica vez, no motor analitico (R/02_prepare.R).
#
# Uso:
#   Rscript construir_bases.R                 # todos os anos 2012-2025
#   Rscript construir_bases.R 2025            # apenas os anos informados
#   Rscript construir_bases.R 2012 2013       # varios anos
# Esses caminhos seguem a mesma arvore do config/config.R (PNAD_RAIZ etc.).
# Saidas secundarias (auditorias/manifestos): outputs_construcao/ (nao versionado).
args_full <- commandArgs(trailingOnly = FALSE)
farg <- grep("^--file=", args_full, value = TRUE)
repo <- if (length(farg)) dirname(normalizePath(sub("^--file=", "", farg[1]), mustWork = TRUE)) else getwd()
source(file.path(repo, "config", "config.R"), local = FALSE)

# --- utilitarios compartilhados dos modulos de construcao -------------------
base_UF_COD <- function() c(11:17, 21:29, 31, 32, 33, 35, 41:43, 50:53)
base_chave_dom <- function() c("Ano", "Trimestre", "UF", "UPA", "V1008", "V1014")
base_chave_pessoa <- function() c(base_chave_dom(), "V2003")
base_positivo <- function(y) is.finite(y) & y > 0
base_renda_limpa <- function(y) { if (!is.numeric(y)) stop("Renda precisa ser numerica"); y[!base_positivo(y)] <- NA_real_; y }
base_sha <- function(f) digest::digest(file = f, algo = "sha256", serialize = FALSE)
base_csv <- function(x, f) {
  dir.create(dirname(f), recursive = TRUE, showWarnings = FALSE)
  data.table::fwrite(x, paste0(f, ".tmp"), na = "NA", bom = TRUE)
  if (!file.rename(paste0(f, ".tmp"), f)) stop("Publicacao CSV falhou: ", f)
  invisible(f)
}
base_unico <- function(x, qual) { if (length(x) != 1L) stop(qual, ": esperado exatamente 1; encontrados ", length(x)); x }

for (f in c("01_fontes.R", "02_extrair_zip.R", "03_importar_parquet.R", "04_auditar_parquets.R"))
  source(file.path(repo, "R", "construir_bases", f), local = FALSE, encoding = "UTF-8")

for (p in c("data.table", "digest", "arrow", "readxl", "PNADcIBGE", "readr"))
  if (!requireNamespace(p, quietly = TRUE)) stop("Pacote ausente: ", p, " | rode Rscript instalar_pacotes.R")

args <- commandArgs(trailingOnly = TRUE)
anos <- if (length(args)) {
  a <- suppressWarnings(as.integer(args))
  if (any(is.na(a)) || !all(a %in% config$years)) stop("Informe anos presentes em config$years (2012:2025).")
  unique(a)
} else config$years

ctx <- list(
  root = repo, code = file.path(repo, "R", "construir_bases"),
  data_root = config$data_root,
  zip = file.path(config$data_root, "zip_files"),
  txt = file.path(config$data_root, "txt"),
  parquet = file.path(config$data_root, config$data_subdir),
  inputs = file.path(config$data_root, "docs", "inputs"),
  dics = file.path(config$data_root, "docs", "dics"),
  visits = config$visits,
  out = file.path(repo, "outputs_construcao"),
  man = file.path(repo, "outputs_construcao", "manifest"),
  run_id = format(Sys.time(), "%Y%m%dT%H%M%S", tz = "America/Sao_Paulo")
)
for (p in c(ctx$txt, ctx$parquet, file.path(ctx$out, "auditoria_zeros_NA"),
            file.path(ctx$out, "validacao_parquet"), ctx$man))
  dir.create(p, recursive = TRUE, showWarnings = FALSE)

message("Inventario das fontes oficiais (ZIPs, inputs, dicionarios)...")
m <- matriz_fontes_base(ctx, anos)
base_csv(m, file.path(ctx$man, "matriz_ano_visita_zip_txt_input_dic.csv"))

meta_total <- list()
for (i in seq_len(nrow(m))) {
  inp <- ler_input_base(m$input[i])          # input card: autoridade de parsing
  dic <- ler_dic_base(m$dicionario[i])       # dicionario: significado, unidade e classe monetaria
  d <- merge(inp, dic, by = "variavel", all.x = TRUE, sort = FALSE)
  if (anyNA(d$monetaria)) stop("Campo do input sem correspondencia no dicionario: ",
                               paste(d$variavel[is.na(d$monetaria)], collapse = ","))
  d[, `:=`(ano = m$ano[i], visita = m$visita[i], input = m$input[i], dicionario = m$dicionario[i])]
  meta_total[[i]] <- d
}
meta_total <- data.table::rbindlist(meta_total)
base_csv(meta_total, file.path(ctx$man, "variaveis_oficiais_por_ano.csv"))
base_csv(meta_total[monetaria == TRUE], file.path(ctx$man, "colunas_monetarias_confirmadas.csv"))
base_csv(meta_total[variavel %in% c("VD4017", "VD4020", "VD4022", "VD5002", "V1032", "V2005")],
         file.path(ctx$man, "especificacao_documental.csv"))

for (i in seq_len(nrow(m))) {
  reconstruir_ano_base(ctx, m[i, ], meta_total[ano == m$ano[i]])
}

message("Construcao concluida. Auditorias e manifestos em: ", ctx$out)
ref <- file.path(ctx$data_root, "manifest_parquets_referencia.csv")
arquivos <- file.path(ctx$parquet, sprintf("PNADC_%d_A%d.parquet", anos, unname(config$visits[as.character(anos)])))
faltantes <- arquivos[!file.exists(arquivos)]
if (length(faltantes)) warning("Parquets ausentes apos a construcao: ", paste(faltantes, collapse = ", "))
if (file.exists(ref)) {
  r <- data.table::fread(ref)
  message("Comparando sha256 com o manifest de referencia da monografia (", basename(ref), ")...")
  ok <- 0L; dif <- 0L
  for (a in anos) {
    f <- file.path(ctx$parquet, sprintf("PNADC_%d_A%d.parquet", a, unname(config$visits[as.character(a)])))
    if (!file.exists(f)) next
    h <- base_sha(f); rr <- r[ano == a]
    if (nrow(rr) == 1L && identical(rr$sha256, h)) ok <- ok + 1L else dif <- dif + 1L
  }
  message(sprintf("Reproducao byte a byte: %d identicos, %d diferentes. Divergencias normalmente indicam novas revisoes oficiais dos ZIPs do IBGE.", ok, dif))
}
