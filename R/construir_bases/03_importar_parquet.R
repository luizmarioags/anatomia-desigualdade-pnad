# ETAPA 1.3 - IMPORTACAO TXT -> PARQUET NOMINAL (com flags de zero original).
# Adaptacao do modulo original R/pipeline_desigualdade_novo_v1/03_importar_input_parquet.R.
# Regras metodologicas preservadas integralmente:
#   - Leitura integral com PNADcIBGE::read_pnadc (microdata + input card oficial);
#   - Toda variavel monetaria (rendimento em R$, confirmada no dicionario) recebe:
#       flag_zero_original_<VAR>  = TRUE quando o valor original era 0;
#       valor recodificado        = NA para zero, negativo e nao finito;
#   - Auditoria de zeros/NA por Brasil, UF, raca e sexo (auditoria_recodificacao_zero_NA_<ano>.csv);
#   - Publicacao atomica com roundtrip: o Parquet reaberto deve reproduzir colunas e valores;
#   - Parquet NOMINAL (deflator_aplicado=FALSE); a deflacao acontece no motor analitico.
# Em relacao ao original, os checkpoints RDS foram substituidos por rejeicao
# explicita de sobreposicao (Parquet existente exige forcar=TRUE).
auditar_rendas_base <- function(d, meta, ano, visita, audit_dir) {
  saida <- list(); vars <- meta$variavel[meta$monetaria == TRUE]
  for (v in vars) {
    y <- d[[v]]; if (!is.numeric(y)) stop("Renda nao numerica no input: ", v)
    grupos <- list(Brasil = rep("Brasil", nrow(d)), UF = as.character(d$UF),
                   raca = as.character(d$V2010), sexo = as.character(d$V2007))
    for (rec in names(grupos)) {
      z <- data.table::data.table(grupo = grupos[[rec]], y = y, w = d$V1032)
      a <- z[, .(n_total = .N, n_NA_original = sum(is.na(y)), n_zero_original = sum(!is.na(y) & y == 0),
                 n_negativo = sum(is.finite(y) & y < 0), n_nao_finito = sum(!is.finite(y) & !is.na(y)),
                 n_positivo_final = sum(base_positivo(y)), peso_expandido_total = sum(w),
                 peso_expandido_positivo = sum(w[base_positivo(y)])), by = grupo]
      a[, `:=`(ano = ano, visita = visita, variavel_origem = v, recorte = rec,
               n_recodificado_NA = n_zero_original + n_negativo + n_nao_finito,
               pct_excluido = 100 * (1 - n_positivo_final / n_total),
               metodo_deflacao = "nao_aplicado", precos_referencia = "nominais",
               status_validacao = "validado")]
      saida[[length(saida) + 1L]] <- a
    }
    data.table::set(d, j = paste0("flag_zero_original_", v), value = !is.na(y) & y == 0)
    data.table::set(d, j = v, value = base_renda_limpa(y))
  }
  base_csv(data.table::rbindlist(saida), file.path(audit_dir, paste0("auditoria_recodificacao_zero_NA_", ano, ".csv")))
  list(dados = d)
}
reconstruir_ano_base <- function(ctx, m, meta, forcar = FALSE) {
  a <- m$ano
  arquivo <- file.path(ctx$parquet, sprintf("PNADC_%d_A%d.parquet", a, m$visita))
  if (file.exists(arquivo)) {
    if (!forcar) { message(sprintf("[%d] Parquet ja existe; reutilizando (use forcar=TRUE para reconstruir): %s", a, arquivo)); return(invisible(arquivo)) }
    warning(sprintf("[%d] Sobregravando Parquet existente por forcar=TRUE.", a))
  }
  txt <- extrair_ano_base(ctx, m)
  message(sprintf("[%d] Parsing com PNADcIBGE::read_pnadc; todas as %d variaveis do input.", a, nrow(meta)))
  raw <- PNADcIBGE::read_pnadc(microdata = txt, input_txt = m$input, vars = NULL)
  problemas <- readr::problems(raw)
  if (nrow(problemas)) {
    base_csv(problemas, file.path(ctx$man, paste0("erros_parsing_", a, ".csv")))
    stop("Erros de parsing no ano ", a)
  }
  d <- data.table::as.data.table(raw); rm(raw); n_original <- nrow(d)
  stopifnot(all(meta$variavel %in% names(d)))
  base_csv(data.frame(variavel = names(d), tipo = vapply(d, function(x) class(x)[1], "")),
           file.path(ctx$man, paste0("schema_", a, ".csv")))
  z <- auditar_rendas_base(d, meta, a, m$visita, file.path(ctx$out, "auditoria_zeros_NA")); d <- z$dados
  stopifnot(nrow(d) == n_original)
  auditar_parquet_base(ctx, d, a, meta, file.path(ctx$out, "validacao_parquet"))
  dir.create(dirname(arquivo), recursive = TRUE, showWarnings = FALSE)
  tmp <- paste0(arquivo, ".tmp_", ctx$run_id)
  arrow::write_parquet(d, tmp, compression = "zstd")
  q <- data.table::as.data.table(arrow::read_parquet(tmp))
  stopifnot(nrow(q) == nrow(d), identical(names(q), names(d)))
  for (v in names(d)) if (!identical(d[[v]], q[[v]])) stop("Divergencia Parquet: ", v)
  auditar_parquet_base(ctx, q, a, meta, file.path(ctx$out, "validacao_parquet"))
  hash <- base_sha(tmp)
  if (!file.rename(tmp, arquivo)) stop("Publicacao Parquet falhou: ", arquivo)
  mf <- data.frame(ano = a, visita = m$visita, linhas = nrow(d), variaveis = ncol(d), sha256 = hash,
                   deflator_aplicado = FALSE, precos = "nominais", input_sha = m$input_sha,
                   zip_sha = m$zip_sha, dic_sha = m$dic_sha, run_id = ctx$run_id)
  base_csv(mf, file.path(ctx$man, paste0("nominal_", a, ".csv")))
  message(sprintf("[%d] %d linhas validadas; Parquet publicado: %s", a, nrow(d), arquivo))
  invisible(arquivo)
}
