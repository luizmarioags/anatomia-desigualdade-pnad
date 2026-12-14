# ETAPA 4: operacao anual e validacoes de integridade das decomposicoes.
concepts <- function(profile) {
  if (profile == "figuras") return(c("ETP", "ETT", "ETF", "ETRPC", "EDTPC"))
  # HTRPC segue a definicao HABITUAL explicitada na metodologia do PDF.
  c("ETP", "ETT", "ETF", "HTRPC", "EDTPC")
}

domain_masks <- function(d, profile) {
  base <- if (profile == "figuras") d$universo_figuras else rep(TRUE, nrow(d))
  # Brasil e UFs. Nas figuras, recortes fazem decomposicao racial DENTRO de
  # cada dominio, nao uma decomposicao ENTRE domínios.
  domains <- list(list(kind = "Brasil", name = "Brasil", mask = base))
  for (uf in UF_CODES) domains[[length(domains)+1L]] <-
     list(kind="UF", name=UF_LABELS[match(uf,UF_CODES)], mask=base & d$UF == uf)
  if (profile == "figuras") {
    cuts <- list(sexo = "sexo", faixa_etaria = "faixa_etaria", superior = "superior",
       ocupacao = "ocupacao", posicao = "posicao", area = "area")
    for (kind in names(cuts)) {
      x <- d[[cuts[[kind]]]]
      for (lvl in sort(unique(stats::na.omit(x)))) domains[[length(domains)+1L]] <-
        list(kind = kind, name = lvl, mask = base & !is.na(x) & x == lvl)
    }
  }
  domains
}

run_year <- function(year, cfg, root_out) {
  log_info("Ano ", year, ": lendo dados originais da PNAD...")
  def <- load_deflators(cfg)
  raw <- read_year(cfg, year)
  source_provenance <- attr(raw, "source_info")
  obj <- prepare_year(raw, def, cfg, year)
  d <- obj$data
  audit_dir <- file.path(root_out, "auditoria")
  write_csv(obj$zeros, file.path(audit_dir, paste0("zeros_", year, ".csv")))
  # Conferir codificacao (01/02/...) e porcentagem de ocupacoes classificadas.
  ocup_audit <- d[, .(n=.N), by=.(VD4011,VD4011_cod,ocupacao)][order(VD4011_cod)]
  write_csv(ocup_audit,file.path(audit_dir,paste0("ocupacoes_codigos_",year,".csv")))
  n_occup_eligible <- d[universo_figuras & all_positive(ETT), .N]
  n_occup_group <- d[universo_figuras & all_positive(ETT) & !is.na(ocupacao), .N]
  log_info("Ano ",year,": codificacao ocupacional: ",n_occup_group," / ",n_occup_eligible,
           " elegiveis com categoria. Conferir auditoria/ocupacoes_codigos_",year,".csv")
  write_csv(source_provenance, file.path(audit_dir, paste0("parquet_",year,".csv")))
  write_csv(attr(def, "proveniencia"), file.path(audit_dir, paste0("deflator_",year,".csv")))
  # A PNAD exige UPA, estrato e peso. A variancia considera as unidades do plano.
  options(survey.lonely.psu = cfg$lonely_psu, survey.adjust.domain.lonely = FALSE)
  plan <- make_design(d, cfg)
  all_rows <- list(); groups <- list(); cover <- list()
  for (profile in cfg$profiles) {
    assert(profile %in% c("monografia", "figuras"), paste("Perfil desconhecido:",profile))
    domains <- domain_masks(d, profile)
    # A agregacao racial e identica em todos os perfis. O recorte etario
    # e as rendas diferem, mas a definicao de grupos NAO muda.
    race <- d$raca3
    for (rent in concepts(profile)) {
      y <- d[[rent]]
      # A amostra do conceito de renda tem elegibilidade PROPRIA.
      eligible <- if (rent %in% c("ETP", "ETT", "ETF")) d$universo_trabalho else d$universo_domicilio
      for (dm in domains) {
        mask <- dm$mask & eligible
        key <- paste(profile, rent, dm$kind, dm$name, sep = "/")
        cov <- data.table::data.table(ano=year, perfil=profile, renda=rent,
          dominio=dm$kind, painel=dm$name, n_dominio=sum(mask,na.rm=TRUE),
          n_renda_positiva=sum(mask & all_positive(y),na.rm=TRUE),
          n_grupo_observado=sum(mask & all_positive(y) & !is.na(race),na.rm=TRUE))
        cover[[length(cover)+1L]] <- cov
        rs <- tryCatch(taylor_decomposition(plan, y, race, mask, year, rent, profile,
             dm$kind, dm$name, cfg), error = function(e) {
               log_info("FALHA: ", key, " | ", conditionMessage(e)); NULL
             })
        if (!is.null(rs)) {
          all_rows[[length(all_rows)+1L]] <- rs$summary
          groups[[length(groups)+1L]] <- rs$group_details
        }
      }
    }
  }
  assert(length(all_rows)>0, paste("Nenhuma decomposicao calculada para", year))
  x <- data.table::rbindlist(all_rows, fill=TRUE)
  # T = dentro + entre; nao truncar resultados pequenos ou com baixa precisao.
  id <- c("ano","perfil","renda","dominio","painel","tipo")
  z <- data.table::dcast(x, stats::as.formula(paste(paste(id,collapse="+"),"~ indicador")),
                          value.var="valor")
  bad <- z[is.finite(total) & (abs(total - dentro - entre) > 1e-8 |
           (is.finite(parcela_dentro_pct) & abs(parcela_dentro_pct+parcela_entre_pct-100)>1e-6))]
  assert(nrow(bad)==0L, paste("Identidade de Theil falhou:",year))
  write_csv(x, file.path(root_out,"tabelas",paste0("decomposicoes_",year,".csv")))
  write_csv(data.table::rbindlist(groups), file.path(root_out,"tabelas",paste0("grupos_",year,".csv")))
  write_csv(data.table::rbindlist(cover), file.path(audit_dir,paste0("cobertura_",year,".csv")))
  x
}
