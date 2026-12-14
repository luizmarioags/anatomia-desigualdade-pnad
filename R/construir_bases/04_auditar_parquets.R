# ETAPA 1.4 - AUDITORIA DOS PARQUETS NOMINAIS.
# Adaptacao do modulo original R/pipeline_desigualdade_novo_v1/04_auditar_parquets.R.
# Validacoes inalteradas: chaves pessoa/domicilio unicas e completas, 4 trimestres,
# 27 UFs, pesos V1032 estritamente positivos, UPA/Estrato sem NA, V1016 igual a
# visita fixada quando presente e rendas monetarias NA ou estritamente positivas.
auditar_parquet_base <- function(ctx, d, ano, meta, valid_dir) {
  req <- c(base_chave_pessoa(), "V2005", "V2007", "V2009", "V2010", "V1032", "Estrato")
  stopifnot(nrow(d) > 0, all(req %in% names(d)), all(as.integer(d$Ano) == ano),
            setequal(as.integer(unique(d$Trimestre)), 1:4), setequal(as.integer(unique(d$UF)), base_UF_COD()))
  stopifnot(!anyNA(d[, ..req]), !anyDuplicated(d[, ..req]),
            all(base_positivo(d$V1032)), !anyNA(d$UPA), !anyNA(d$Estrato))
  visita <- unname(ctx$visits[as.character(ano)])
  if ("V1016" %in% names(d)) stopifnot(all(as.integer(d$V1016) == visita))
  for (v in meta$variavel[meta$monetaria == TRUE]) stopifnot(all(is.na(d[[v]]) | base_positivo(d[[v]])))
  audit <- data.frame(ano = ano, visita = visita, n = nrow(d),
                      domicilios = nrow(unique(d[, ..base_chave_dom()])), ufs = length(unique(d$UF)),
                      upas = length(unique(d$UPA)), estratos = length(unique(d$Estrato)),
                      peso_expandido = sum(d$V1032), duplicadas = anyDuplicated(d[, ..base_chave_pessoa()]),
                      status = "validado",
                      visita_validada_por = if ("V1016" %in% names(d)) "V1016_e_fontes" else "ZIP_membro_input_dicionario")
  base_csv(audit, file.path(valid_dir, paste0("auditoria_parquet_", ano, ".csv")))
  invisible(audit)
}
