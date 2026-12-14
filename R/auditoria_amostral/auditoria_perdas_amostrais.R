#!/usr/bin/env Rscript
# =============================================================================
# AUDITORIA QUANTITATIVA DAS PERDAS AMOSTRAIS — Projeto TCC_PNAD_2026
# Monografia "Anatomia da Desigualdade Brasileira" (Theil T e L por raca, 2012-2025)
#
# EXECUCAO ISOLADA E ADITIVA. NAO altera scripts, Parquets, tabelas ou figuras
# oficiais; grava SOMENTE em outputs/auditoria_perdas_amostrais/ do repositorio.
#
# Objetivo: reconstruir, por ano (2012-2025), universo (A_figuras / B_monografia)
# e conceito de rendimento (ETP, ETT, ETF, ETRPC, EDTPC, HTRPC), o fluxo
# completo de perdas amostrais desde a base anual ate a amostra final usada
# pelo modulo de Theil, REPRODUZINDO os criterios efetivos do pipeline
# (PNAD_Taylor_Repo: 01_load_data.R, 02_prepare.R, 04_process.R, 03_theil_taylor.R).
#
# Estados ORIGINAIS de rendimento: os Parquets entregues foram gerados por
# R/pipeline_desigualdade_novo_v1/03_importar_input_parquet.R, que (i) gravou
# flag_zero_original_<V> = TRUE quando o valor IBGE original era exatamente 0 e
# (ii) aplicou renda_limpa (zero -> NA) aos proprios arquivos. Logo:
#   valor atual positivo         => originalmente POSITIVO
#   valor atual NA + flag TRUE   => originalmente ZERO (recodificado)
#   valor atual NA + flag FALSE  => originalmente AUSENTE (NA do IBGE)
#   negativos/nao-finitos atuais => nao existem (VD* do IBGE; ver relatorio)
#
# Etapas sequenciais (atribuicao na PRIMEIRA etapa de saida; convencao da
# auditoria, pois o pipeline testa raca e renda simultaneamente em um unico `&`):
#   E0 base anual | E1 estrutural (leitura estrita: 0 perdas) |
#   E2 demografica (faixa etaria do universo; conceitos domiciliares exigem
#   elegibilidade V2005 in 1:16) | E3 forca de trabalho (VD4001==1; so universo
#   A) | E4 classificacao racial valida (raca3) | E5 disponibilidade do
#   rendimento (conceitos individuais + EDTPC, por estado original; conceitos
#   construidos ETRPC/HTRPC passam direto para E6) | E6 construcao domiciliar
#   (ETRPC base ETT; HTRPC base habitual; por causa dominante) |
#   E7 residual (esperado zero) | E8 amostra final (= n oficial do pipeline).
#
# Uso:
#   Rscript auditoria_perdas_amostrais.R              # todos os anos 2012-2025
#   Rscript auditoria_perdas_amostrais.R 2025         # apenas os anos pedidos
#   Rscript auditoria_perdas_amostrais.R relatorios   # so consolidar + relatorio + LaTeX
#
# Pacotes: data.table, arrow, readxl (os mesmos do pipeline).
# =============================================================================

args_full <- commandArgs(trailingOnly = FALSE)
farg <- grep("^--file=", args_full, value = TRUE)
script_dir <- if (length(farg)) dirname(normalizePath(sub("^--file=", "", farg[1L]), mustWork = TRUE)) else getwd()
# Neste repositorio publico o script vive em R/auditoria_amostral/; a raiz do
# repositorio (config/ + R/) fica dois niveis acima. As saidas de novas
# execucoes vao para outputs/auditoria_perdas_amostrais/ (nao versionado); o
# congelamento da rodada original permanece em resultados/auditoria_perdas_amostrais/.
repo <- dirname(dirname(script_dir))
aud_root <- file.path(repo, "outputs", "auditoria_perdas_amostrais")
if (!dir.exists(file.path(repo, "R", "00_utility.R"))) stop("Estrutura inesperada: motor R/ ausente na raiz do repositorio", call. = FALSE)
source(file.path(repo, "config", "config.R"), local = FALSE)
for (f in c("00_utility.R", "01_load_data.R", "02_prepare.R", "03_theil_taylor.R",
            "04_process.R"))
  source(file.path(repo, "R", f), local = FALSE, encoding = "UTF-8")
require_packages(c("data.table", "arrow", "readxl"))

args <- commandArgs(trailingOnly = TRUE)
relatorios_only <- length(args) > 0L && any(args == "relatorios")
years_req <- if (relatorios_only) integer() else if (length(args)) {
  requested <- suppressWarnings(as.integer(args))
  assert(all(!is.na(requested) & requested %in% config$years),
         "Informe anos presentes em config$years (ou 'relatorios').")
  unique(requested)
} else config$years

subdir <- function(...) file.path(aud_root, ...)
for (dd in c("csv", "csv/partes", "relatorios", "latex", "logs"))
  dir.create(subdir(dd), showWarnings = FALSE, recursive = TRUE)

log_file <- subdir("logs", paste0("auditoria_", format(Sys.time(), "%Y%m%d_%H%M%S"), ".log"))
log_aud <- function(...) {
  msg <- paste0(format(Sys.time(), "[%Y-%m-%d %H:%M:%S] "), paste0(..., collapse = ""))
  message(msg)
  cat(msg, "\n", file = log_file, append = TRUE)
}

# --- constantes -----------------------------------------------------------------
MAP_FONTE <- c(ETP = "VD4017", ETT = "VD4020", ETF = "VD4022",
               EDTPC = "VD5002", ETRPC = NA_character_, HTRPC = NA_character_)
CONCEITOS_A <- c("ETP", "ETT", "ETF", "ETRPC", "EDTPC")   # perfil figuras (Tabela 4.2)
CONCEITOS_B <- c("ETP", "ETT", "ETF", "EDTPC", "HTRPC")   # perfil monografia (sem ETRPC)
TABELA_4_2 <- c(ETP = 146768L, ETT = 146947L, ETF = 151388L,
                ETRPC = 75282L, EDTPC = 158168L)
ESTADOS_ROT <- c("positivo", "zero_original", "ausente_original", "negativo",
                 "nao_finito", "zero_atual")
VARS_ORIGEM <- c("VD4017", "VD4019", "VD4020", "VD4022", "VD5002")

fmt_i <- function(x) formatC(as.numeric(x), format = "f", digits = 0,
                             big.mark = ".", decimal.mark = ",")
fmt_p <- function(x, dg = 1) formatC(as.numeric(x), format = "f", digits = dg,
                                     big.mark = ".", decimal.mark = ",")
pctf <- function(num, den) if (!is.finite(num) || !is.finite(den) || den == 0) NA_real_ else 100 * num / den
is_true_strict <- function(v) !is.na(v) & v == TRUE
is_NA_logico <- function(v) is.na(v)

# Estado ORIGINAL por linha: 1 positivo | 2 zero original | 3 ausente original |
# 4 negativo | 5 nao finito | 6 zero atual (recodificacao pendente) | 0 indeterminado.
estado_original <- function(x, flag) {
  x <- as.numeric(x)
  flag <- if (length(flag) == length(x)) as.logical(flag) else rep(NA, length(x))
  out <- integer(length(x))
  out[!is.na(x) & x > 0] <- 1L
  out[is.na(x) & is_true_strict(flag)] <- 2L
  out[is.na(x) & is_NA_logico(flag) == FALSE & !is_true_strict(flag)] <- 3L
  out[!is.na(x) & x < 0] <- 4L
  out[!is.na(x) & !is.finite(x)] <- 5L
  out[!is.na(x) & is.finite(x) & x == 0] <- 6L
  out
}

md_table <- function(df) {
  if (!nrow(df)) return("_vazio_\n")
  df[] <- lapply(df, as.character)
  head <- paste0("| ", paste(names(df), collapse = " | "), " |")
  sep <- paste0("|", paste(rep("-", ncol(df)), collapse = "-----|"), "|")
  rows <- apply(df, 1, function(r) paste0("| ", paste(r, collapse = " | "), " |"))
  paste(c(head, sep, rows), collapse = "\n")
}
md_dt <- function(dt, fmt = list()) {
  x <- data.table::copy(dt)
  for (cn in intersect(names(fmt), names(x))) x[, (cn) := fmt[[cn]](get(cn))]
  md_table(x)
}

# =============================================================================
# AUDITORIA DE UM ANO
# =============================================================================
auditar_ano <- function(year, cfg) {
  t0 <- Sys.time()
  visita <- unname(cfg$visits[as.character(year)])
  log_aud("Ano ", year, " (visita A", visita, "): lendo microdados com read_year()...")
  def <- load_deflators(cfg)
  raw <- read_year(cfg, year)
  fonte <- attr(raw, "source_info")
  n_base <- nrow(raw)

  testes <- list()
  add_teste <- function(descricao, esperado, obtido, ok) {
    testes[[length(testes) + 1L]] <<- data.table::data.table(
      ano = year, teste = descricao, esperado = paste(esperado, collapse = ";"),
      obtido = paste(obtido, collapse = ";"),
      status = if (isTRUE(ok)) "aprovado" else "FALHOU")
  }

  # Estados originais ANTES de prepare_year (raw nao e alterado por ele).
  est <- list(); flags_faltantes <- character()
  for (v in VARS_ORIGEM) {
    fname <- paste0("flag_zero_original_", v)
    if (!fname %in% names(raw)) flags_faltantes <- c(flags_faltantes, v)
    est[[v]] <- estado_original(raw[[v]], if (fname %in% names(raw)) raw[[fname]] else NA)
  }
  if (length(flags_faltantes))
    log_aud("AVISO ", year, ": sem flag_zero_original para: ",
            paste(flags_faltantes, collapse = ", "),
            " (zeros originais ficariam indeterminados).")
  # Paridade com a auditoria de zeros oficial (base total).
  par_z <- file.path(repo, "outputs", "auditoria", paste0("zeros_", year, ".csv"))
  if (file.exists(par_z)) {
    zz <- data.table::fread(par_z, encoding = "UTF-8")
    for (v in intersect(zz$variavel, VARS_ORIGEM)) {
      meu <- sum(est[[v]] == 2L)
      ofi <- zz$zero_original_flag[zz$variavel == v]
      add_teste(paste0("zeros originais vs outputs/auditoria/zeros_", year, ".csv (", v, ")"),
                ofi, meu, isTRUE(meu == ofi))
    }
  }
  keycols <- c("Ano", "Trimestre", "UF", "UPA", "V1008", "V1014", "V2003")
  dup_ok <- !anyNA(raw[, mget(keycols)]) && !anyDuplicated(raw[, mget(keycols)])
  add_teste("chave individual unica (Ano,Trimestre,UF,UPA,V1008,V1014,V2003)",
            "sem duplicacoes/NA", NA, dup_ok)

  log_aud("Ano ", year, ": preparando conceitos com prepare_year() (fluxo oficial)...")
  obj <- prepare_year(raw, def, cfg, year)
  d <- obj$data
  # Flags normalizadas para logico Estrito (NA preservado como NA).
  for (v in VARS_ORIGEM) {
    fn <- paste0("flag_zero_original_", v)
    if (!fn %in% names(d)) d[, (fn) := NA_logical_]
    else d[, (fn) := as.logical(get(fn))]
  }
  # Alinhamento posicional raw -> preparado (garante uso por posicao).
  kd <- c("Ano", "Trimestre", "UF", "UPA", "V1008", "V1014")
  idr <- do.call(paste, c(raw[, mget(kd)], sep = "_"))
  add_teste("alinhamento posicional raw<->preparado (id_dom)",
            "id_dom idêntico linha a linha",
            identical(idr, d$id_dom), identical(idr, d$id_dom))
  add_teste("alinhamento posicional raw<->preparado (idade)",
            "V2009 idêntico linha a linha",
            identical(as.integer(raw$V2009), d$idade), identical(as.integer(raw$V2009), d$idade))
  add_teste("alinhamento posicional raw<->preparado (V2005 inteiro)",
            "V2005 convertido idêntico",
            identical(as_int_code(raw$V2005, "V2005"), d$V2005),
            identical(as_int_code(raw$V2005, "V2005"), d$V2005))

  # Mascaras basicas (identicas as do pipeline).
  m_faixa_A <- !is.na(d$idade) & d$idade >= 25 & d$idade <= 64
  m_idade_B <- !is.na(d$idade) & d$idade >= 14
  m_eligdom <- d$elegivel_domicilio == TRUE
  m_forca <- d$dentro_forca == TRUE
  m_raca <- !is.na(d$raca3)
  peso <- d$peso

  # --- reconstrucao domiciliar (espelha 02_prepare.R) ---------------------------
  elig_ct <- sum(m_eligdom)
  ed <- d[which(m_eligdom), .(id_dom, idade, ETT, trabalho_habitual,
                              flag_zero_original_VD4020, flag_zero_original_VD4019)]
  domin <- ed[, {
    adulto <- !is.na(idade) & idade >= 14
    ok_idade <- !anyNA(idade)
    n_ad <- sum(adulto)
    y_e <- ETT[adulto]; y_h <- trabalho_habitual[adulto]
    f_e <- flag_zero_original_VD4020[adulto]; f_h <- flag_zero_original_VD4019[adulto]
    .(n_elegiveis = .N, n_adultos = n_ad, ok_idade = ok_idade,
      tem_adulto = n_ad > 0, ett_ok = !anyNA(y_e), hab_ok = !anyNA(y_h),
      etrpc_valor = if (!ok_idade || n_ad == 0L || anyNA(y_e)) NA_real_ else sum(y_e) / .N,
      htrpc_valor = if (!ok_idade || n_ad == 0L || anyNA(y_h)) NA_real_ else sum(y_h) / .N,
      n_ad_sem_ett = sum(is.na(y_e)),
      n_ad_sem_ett_zero = sum(is.na(y_e) & is_true_strict(f_e)),
      n_ad_sem_ett_aus = sum(is.na(y_e) & !is_true_strict(f_e)),
      n_ad_sem_hab = sum(is.na(y_h)),
      n_ad_sem_hab_zero = sum(is.na(y_h) & is_true_strict(f_h)),
      n_ad_sem_hab_aus = sum(is.na(y_h) & !is_true_strict(f_h)))
  }, by = id_dom]
  domin[, valido_etrpc := ok_idade & tem_adulto & ett_ok]
  domin[, valido_htrpc := ok_idade & tem_adulto & hab_ok]
  domin[, causa_etrpc := data.table::fcase(!ok_idade, "idade_invalida",
                                           n_adultos == 0L, "sem_adulto_14",
                                           !ett_ok, "adulto_sem_renda",
                                           default = "valido")]
  domin[, causa_htrpc := data.table::fcase(!ok_idade, "idade_invalida",
                                           n_adultos == 0L, "sem_adulto_14",
                                           !hab_ok, "adulto_sem_renda",
                                           default = "valido")]
  j <- match(d$id_dom, domin$id_dom)
  recal_e <- domin$etrpc_valor[j]; recal_h <- domin$htrpc_valor[j]
  pos_ok_e <- all((domin$valido_etrpc[j] & m_eligdom) == (!is.na(d$ETRPC) & d$ETRPC > 0))
  pos_ok_h <- all((domin$valido_htrpc[j] & m_eligdom) == (!is.na(d$HTRPC) & d$HTRPC > 0))
  val_ok_e <- isTRUE(all.equal(recal_e[m_eligdom], d$ETRPC[m_eligdom],
                               tolerance = 1e-10, scale = 1))
  val_ok_h <- isTRUE(all.equal(recal_h[m_eligdom], d$HTRPC[m_eligdom],
                               tolerance = 1e-10, scale = 1))
  add_teste("ETRPC: validade domiciliar reconstruida == padrao NA do pipeline",
            "vetores identicos", NA, pos_ok_e)
  add_teste("HTRPC: validade domiciliar reconstruida == padrao NA do pipeline",
            "vetores identicos", NA, pos_ok_h)
  add_teste("ETRPC: valores recalculados == pipeline (tol 1e-10)", "all.equal", NA, val_ok_e)
  add_teste("HTRPC: valores recalculados == pipeline (tol 1e-10)", "all.equal", NA, val_ok_h)

  # --- fluxo sequencial por universo x conceito -----------------------------------
  m_e2 <- function(univ, conc) {
    if (univ == "A") {
      if (conc %in% c("ETRPC", "EDTPC")) return(m_faixa_A & m_eligdom)
      return(m_faixa_A)
    }
    if (conc %in% c("ETP", "ETT", "ETF")) return(m_idade_B)
    m_eligdom
  }
  m_e2_fora_faixa <- function(univ, conc) {
    if (univ == "A") return(!(m_faixa_A))
    if (conc %in% c("ETP", "ETT", "ETF")) return(!(m_idade_B))
    rep(FALSE, length(m_eligdom))  # B/domiciliar: sem perda de faixa; perda e elegibilidade
  }
  dom_ok_conc <- function(conc) switch(conc,
    ETRPC = domin$valido_etrpc[j], HTRPC = domin$valido_htrpc[j],
    rep(TRUE, nrow(d)))
  renda_pos <- function(conc) switch(conc,
    ETP = all_positive(d$ETP), ETT = all_positive(d$ETT), ETF = all_positive(d$ETF),
    EDTPC = all_positive(d$EDTPC), ETRPC = all_positive(d$ETRPC),
    HTRPC = all_positive(d$HTRPC))
  estado_conc <- function(conc) {
    v <- MAP_FONTE[[conc]]
    if (is.na(v)) return(rep(NA_integer_, nrow(d)))
    est[[v]]
  }
  causa_conc <- function(conc) switch(conc,
    ETRPC = domin$causa_etrpc[j], HTRPC = domin$causa_htrpc[j],
    rep(NA_character_, nrow(d)))

  linhas_fluxo <- list(); linhas_multi <- list(); linhas_class <- list()
  for (univ in c("A", "B")) {
    conceitos <- if (univ == "A") CONCEITOS_A else CONCEITOS_B
    rot_u <- paste0(univ, " (", if (univ == "A") "figuras" else "monografia", ")")
    for (conc in conceitos) {
      construido <- conc %in% c("ETRPC", "HTRPC")
      m2 <- m_e2(univ, conc)
      s1 <- rep(TRUE, nrow(d)); s2 <- m2
      s3 <- if (univ == "A") s2 & m_forca else s2
      s4 <- s3 & m_raca
      pos <- renda_pos(conc)
      s5 <- if (construido) s4 else s4 & pos
      dom_ok <- dom_ok_conc(conc)
      s6 <- s5 & dom_ok
      s7 <- if (construido) s6 & pos else s6
      s8 <- s7
      ein <- sum; epin <- function(m) sum(peso[m])
      e2_excl <- s1 & !s2
      e2_fora <- e2_excl & m_e2_fora_faixa(univ, conc)
      e2_dom <- if (univ == "A" && conc %in% c("ETRPC", "EDTPC")) e2_excl & !e2_fora else
        if (univ == "B" && conc %in% c("EDTPC", "HTRPC")) e2_excl else
          rep(FALSE, nrow(d))
      e5_excl <- s4 & !s5
      ee <- estado_conc(conc)
      e5_zero <- e5_excl & ee == 2L; e5_na <- e5_excl & ee == 3L
      e5_neg <- e5_excl & ee == 4L; e5_inf <- e5_excl & ee == 5L
      e5_zat <- e5_excl & ee == 6L; e5_ind <- e5_excl & (ee == 0L | is.na(ee))
      e6_excl <- s5 & !dom_ok
      cau <- causa_conc(conc)
      e6_idade <- e6_excl & cau == "idade_invalida"
      e6_semad <- e6_excl & cau == "sem_adulto_14"
      e6_renda <- e6_excl & cau == "adulto_sem_renda"
      lf <- data.table::data.table(
        ano = year, visita = visita, universo = rot_u, conceito = conc,
        n_e0_base = ein(s1), pop_e0 = epin(s1),
        n_e1_estrutural = ein(s1), excl_e1_estrutural = 0L,
        n_e2_demografica = ein(s2), excl_e2 = ein(e2_excl),
        e2_fora_faixa = ein(e2_fora), e2_nao_elegivel_domiciliar = ein(e2_dom),
        n_e3_forca = ein(s3), excl_e3_forca = ein(s2 & !s3),
        n_e4_racial = ein(s4), excl_e4_sem_raca = ein(s3 & !m_raca),
        n_e5_renda = ein(s5), excl_e5_sem_renda_positiva = ein(e5_excl),
        e5_zero_original = ein(e5_zero), e5_ausente_original = ein(e5_na),
        e5_negativo = ein(e5_neg), e5_nao_finito = ein(e5_inf),
        e5_zero_atual = ein(e5_zat), e5_indeterminado = ein(e5_ind),
        n_e6_domiciliar = ein(s6), excl_e6_domicilio_invalido = ein(e6_excl),
        e6_sm_idade = ein(e6_idade), e6_sm_adulto = ein(e6_semad),
        e6_adulto_sem_renda = ein(e6_renda),
        n_e7_residual = ein(s7), excl_e7_residual = ein(s6 & !s7),
        n_final = ein(s8), pop_final = epin(s8),
        retencao_pct_base = pctf(ein(s8), ein(s1)),
        retencao_ponderada_pct_base = pctf(epin(s8), epin(s1)),
        retencao_pct_potenciais = pctf(ein(s8), ein(s3)))
      excl_cols <- grep("^excl_", names(lf), value = TRUE)
      soma_excl <- sum(unlist(lapply(excl_cols, function(cn) lf[[cn]])))
      ident_ok <- lf$n_e0_base - soma_excl == lf$n_final
      add_teste(paste0("identidade do fluxo (E0 - exclusoes = final) ", rot_u, "/", conc),
                lf$n_final, lf$n_e0_base - soma_excl, isTRUE(ident_ok))
      add_teste(paste0("renda final estritamente positiva ", rot_u, "/", conc),
                ein(s8), sum(pos & s8), isTRUE(sum(pos & s8) == ein(s8)))
      if (construido)
        add_teste(paste0("residual zero apos domicilio valido ", rot_u, "/", conc),
                  0L, ein(s6 & !s7), isTRUE(ein(s6 & !s7) == 0L))
      # Multi-motivos: condicoes independentes sobre a base total (nao somar).
      lm <- data.table::data.table(
        ano = year, universo = rot_u, conceito = conc,
        denominador = "base anual total; condicoes independentes (sobrepostas)",
        n_base = ein(s1), c_demografico_out = ein(!m2),
        c_fora_forca = if (univ == "A") ein(!m_forca) else NA_integer_,
        c_sem_raca = ein(!m_raca),
        c_zero_original = ein(ee == 2L), c_ausente_original = ein(ee == 3L),
        c_negativo = ein(ee == 4L), c_nao_finito = ein(ee == 5L),
        c_domicilio_invalido = if (construido) ein(m_eligdom & !dom_ok) else NA_integer_,
        n_final = ein(s8))
      # Classificacao por estado original em dois escopos.
      rot_ee <- ESTADOS_ROT[pmax(ee, 1L)]
      rot_ee[ee == 0L | is.na(ee)] <- NA_character_
      tab1 <- table(factor(rot_ee[s1], levels = ESTADOS_ROT))
      tab3 <- table(factor(rot_ee[s3], levels = ESTADOS_ROT))
      lc <- data.table::data.table(
        ano = year, universo = rot_u, conceito = conc,
        fonte_origem = MAP_FONTE[[conc]],
        escopo = c("base_total", "potencialmente_elegiveis"),
        n = c(ein(s1), ein(s3)),
        n_positivo = c(tab1["positivo"], tab3["positivo"]),
        n_zero_original = c(tab1["zero_original"], tab3["zero_original"]),
        n_ausente_original = c(tab1["ausente_original"], tab3["ausente_original"]),
        n_negativo = c(tab1["negativo"], tab3["negativo"]),
        n_nao_finito = c(tab1["nao_finito"], tab3["nao_finito"]),
        n_zero_atual = c(tab1["zero_atual"], tab3["zero_atual"]))
      lc[, pct_zero_original := 100 * n_zero_original / n]
      lc[, pct_ausente_original := 100 * n_ausente_original / n]
      linhas_fluxo[[length(linhas_fluxo) + 1L]] <- lf
      linhas_multi[[length(linhas_multi) + 1L]] <- lm
      linhas_class[[length(linhas_class) + 1L]] <- lc
    }
  }
  fluxo <- data.table::rbindlist(linhas_fluxo)
  multi <- data.table::rbindlist(linhas_multi)
  clas <- data.table::rbindlist(linhas_class, fill = TRUE)

  # Reconciliacao com o n oficial do pipeline (decomposicoes_<ano>.csv).
  ofi_file <- file.path(repo, "outputs", "tabelas", paste0("decomposicoes_", year, ".csv"))
  if (file.exists(ofi_file)) {
    ofi <- data.table::fread(ofi_file, encoding = "UTF-8")
    ofi_n <- ofi[ofi$dominio == "Brasil" & ofi$painel == "Brasil" &
                   ofi$indicador == "total" & ofi$tipo == "T",
                 .(perfil, renda, n_oficial = n)]
    fluxo[, n_oficial_pipeline := NA_integer_]
    for (k in seq_len(nrow(fluxo))) {
      perf <- if (fluxo$universo[k] == "A (figuras)") "figuras" else "monografia"
      orow <- unique(ofi_n$n_oficial[ofi_n$perfil == perf &
                                       ofi_n$renda == fluxo$conceito[k]])
      if (length(orow) == 1L) fluxo$n_oficial_pipeline[k] <- as.integer(orow)
      add_teste(paste0("n final == n oficial do pipeline (", perf, "/",
                       fluxo$conceito[k], ", ", year, ")"),
                orow, fluxo$n_final[k],
                isTRUE(length(orow) == 1L && fluxo$n_final[k] == orow))
    }
  }
  if (year == 2025L) {
    for (conc in names(TABELA_4_2)) {
      meu <- fluxo$n_final[fluxo$conceito == conc & fluxo$universo == "A (figuras)"]
      add_teste(paste0("Tabela 4.2 da monografia (", conc, ", 2025)"),
                unname(TABELA_4_2[[conc]]), meu,
                isTRUE(length(meu) == 1L && as.integer(meu) == unname(TABELA_4_2[[conc]])))
    }
  }

  # --- auditoria domiciliar (escopo de construcao; todas as idades) ---------------
  dom_linhas <- function(tag, val_col, ok_col, zcol, acol) {
    val_bool <- domin[[val_col]]; inv <- !val_bool
    sem_renda_inv <- domin$ok_idade & domin$n_adultos > 0 & !domin[[ok_col]] & inv
    dd <- data.table::data.table(
      medida = c("domicilios_com_morador_elegivel", "com_idade_valida",
                 "com_adulto_14_mais", "validos_construcao", "invalidados_total",
                 "invalidados_idade", "invalidados_sem_adulto",
                 "invalidados_adulto_sem_renda",
                 "pessoas_elegiveis_em_domicilios_validos",
                 "pessoas_elegiveis_em_domicilios_invalidos",
                 "pessoas_afetadas_causa_idade", "pessoas_afetadas_causa_sem_adulto",
                 "pessoas_afetadas_causa_adulto_sem_renda",
                 "adultos_sem_renda_zero_original", "adultos_sem_renda_ausente_original"),
      valor = c(nrow(domin), sum(domin$ok_idade), sum(domin$n_adultos > 0),
                sum(val_bool), sum(inv),
                sum(!domin$ok_idade), sum(domin$ok_idade & domin$n_adultos == 0L),
                sum(sem_renda_inv),
                sum(domin$n_elegiveis[val_bool]), sum(domin$n_elegiveis[inv]),
                sum(domin$n_elegiveis[!domin$ok_idade]),
                sum(domin$n_elegiveis[domin$ok_idade & domin$n_adultos == 0L]),
                sum(domin$n_elegiveis[sem_renda_inv]),
                sum(domin[[zcol]][inv]), sum(domin[[acol]][inv])))
    dd[, conceito := tag]
    dd
  }
  dom_ano <- data.table::rbindlist(list(
    dom_linhas("ETRPC", "valido_etrpc", "ett_ok", "n_ad_sem_ett_zero", "n_ad_sem_ett_aus"),
    dom_linhas("HTRPC", "valido_htrpc", "hab_ok", "n_ad_sem_hab_zero", "n_ad_sem_hab_aus")))
  dom_ano[, ano := year]
  add_teste("pessoas elegiveis: validos + invalidos = total elegivel (ETRPC)",
            elig_ct, sum(dom_ano[dom_ano$conceito == "ETRPC" &
               grepl("^pessoas_elegiveis_em_", dom_ano$medida), valor]),
            isTRUE(sum(dom_ano[dom_ano$conceito == "ETRPC" &
               grepl("^pessoas_elegiveis_em_", dom_ano$medida), valor]) == elig_ct))
  dist_e <- domin[, .(conceito = "ETRPC", n_adultos, valido = valido_etrpc)]
  dist_h <- domin[, .(conceito = "HTRPC", n_adultos, valido = valido_htrpc)]
  dist_tab <- data.table::rbindlist(list(dist_e, dist_h))[
    , .(n_domicilios = .N), by = .(conceito, n_adultos, valido)]
  dist_tab[, ano := year]

  # --- recortes da amostra final (somente 2025): raca, sexo, UF --------------------
  recortes <- NULL
  if (year == 2025L) {
    sexo_g <- data.table::fcase(d$V2007 == 1, "Homens", d$V2007 == 2, "Mulheres",
                                default = NA_character_)
    rr <- list()
    for (univ in c("A", "B")) {
      conceitos <- if (univ == "A") CONCEITOS_A else CONCEITOS_B
      rot_u <- paste0(univ, " (", if (univ == "A") "figuras" else "monografia", ")")
      for (conc in conceitos) {
        construido <- conc %in% c("ETRPC", "HTRPC")
        sm <- m_e2(univ, conc)
        if (univ == "A") sm <- sm & m_forca
        sm <- sm & m_raca & renda_pos(conc)
        if (construido) sm <- sm & dom_ok_conc(conc)
        for (rec in list(list(nm = "raca3", g = d$raca3),
                         list(nm = "sexo", g = sexo_g),
                         list(nm = "UF", g = UF_LABELS[match(d$UF, UF_CODES)]))) {
          tab <- data.table::data.table(g = rec$g, w = peso)[sm == TRUE,
            .(n = .N, populacao_expandida = sum(w)), by = "g"]
          data.table::setnames(tab, "g", "categoria")
          tab[, `:=`(recorte = rec$nm, universo = rot_u, conceito = conc,
                     aviso_baixa_cobertura = n < 30L)]
          rr[[length(rr) + 1L]] <- tab
        }
      }
    }
    recortes <- data.table::rbindlist(rr, fill = TRUE)
    n_et <- fluxo$n_final[fluxo$conceito == "ETT" & fluxo$universo == "A (figuras)"]
    soma_r <- sum(recortes$n[recortes$recorte == "raca3" & recortes$conceito == "ETT" &
                               recortes$universo == "A (figuras)"])
    add_teste("recortes raciais somam o total de raca valida (A/ETT, 2025)",
              n_et, soma_r, isTRUE(soma_r == n_et))
  }

  # --- gravacao das partes anuais --------------------------------------------------
  write_csv(fluxo, subdir("csv", "partes", paste0("fluxo_", year, ".csv")))
  write_csv(multi, subdir("csv", "partes", paste0("multiplo_", year, ".csv")))
  write_csv(clas, subdir("csv", "partes", paste0("class_", year, ".csv")))
  write_csv(dom_ano, subdir("csv", "partes", paste0("domiciliar_", year, ".csv")))
  write_csv(dist_tab, subdir("csv", "partes", paste0("dist_adultos_", year, ".csv")))
  if (length(testes))
    write_csv(data.table::rbindlist(testes), subdir("csv", "partes", paste0("testes_", year, ".csv")))
  if (!is.null(recortes))
    write_csv(recortes, subdir("csv", "partes", paste0("recortes_", year, ".csv")))
  write_csv(data.table::data.table(ano = year, visita = visita, arquivo = fonte$arquivo,
                                   bytes = fonte$bytes, md5 = fonte$md5),
            subdir("csv", "partes", paste0("fontes_", year, ".csv")))
  telapse <- round(as.numeric(difftime(Sys.time(), t0, units = "secs")), 1)
  log_aud("Ano ", year, ": partes gravadas (", nrow(fluxo), " linhas de fluxo, ",
          length(testes), " testes) em ", telapse, " s.")
  invisible(TRUE)
}

# =============================================================================
# CONSOLIDACAO + RELATORIO + LATEX
# =============================================================================
consolidar <- function() {
  partes <- function(pref) sort(list.files(subdir("csv", "partes"),
                                            pattern = paste0("^", pref, "_[0-9]{4}\\.csv$"),
                                            full.names = TRUE))
  ler <- function(files) if (!length(files)) NULL else
    data.table::rbindlist(lapply(files, function(f) data.table::fread(f, encoding = "UTF-8")),
                          fill = TRUE)
  fluxo <- ler(partes("fluxo")); multi <- ler(partes("multiplo"))
  clas <- ler(partes("class")); dom <- ler(partes("domiciliar"))
  dist <- ler(partes("dist_adultos")); testes <- ler(partes("testes"))
  fontes <- ler(partes("fontes")); recortes <- ler(partes("recortes"))
  if (is.null(fluxo)) stop("Nenhuma parte anual calculada; execute com anos.", call. = FALSE)
  anos <- sort(unique(fluxo$ano))
  has25 <- 2025L %in% anos
  log_aud("Consolidando ", length(anos), " ano(s): ", paste(anos, collapse = ", "), ".")
  write_csv(fluxo, subdir("csv", "fluxo_amostral_2012_2025.csv"))
  write_csv(multi, subdir("csv", "exclusoes_multiplos_motivos.csv"))
  write_csv(clas, subdir("csv", "classificacao_rendimentos_2012_2025.csv"))
  if (has25) {
    write_csv(dom[dom$ano == 2025L, .(conceito, medida, valor)],
              subdir("csv", "auditoria_domiciliar_2025.csv"))
    d25 <- dist[dist$ano == 2025L, .(conceito, n_adultos, valido, n_domicilios)]
    data.table::setorder(d25, conceito, valido, n_adultos)
    write_csv(d25, subdir("csv", "distribuicao_adultos_domicilios_2025.csv"))
    if (!is.null(recortes) && nrow(recortes))
      write_csv(recortes, subdir("csv", "amostra_final_recortes_2025.csv"))
  } else {
    log_aud("AVISO: 2025 nao calculado; arquivos *_2025 omitidos.")
  }

  # comparacao_tabela_4_2.csv
  comp <- data.table::data.table(conceito = names(TABELA_4_2),
                                 n_publicado_tabela_4_2 = unname(TABELA_4_2))
  f25 <- if (has25) fluxo[fluxo$ano == 2025L & fluxo$universo == "A (figuras)",
                          .(conceito, n_reproduzido = n_final,
                            n_oficial_pipeline = n_oficial_pipeline)] else
    data.table::data.table(conceito = character(), n_reproduzido = integer(),
                           n_oficial_pipeline = integer())
  comp <- f25[comp, on = "conceito"]
  comp[, diferenca := n_reproduzido - n_publicado_tabela_4_2]
  comp[, status := data.table::fifelse(is.na(diferenca), "nao_calculado",
          data.table::fifelse(diferenca == 0L, "identico", "DIVERGENTE"))]
  if (has25) {
    b25 <- fluxo[fluxo$ano == 2025L & fluxo$universo == "B (monografia)",
                 .(conceito, n_reproduzido = n_final, n_oficial_pipeline = n_oficial_pipeline)]
    b25[, `:=`(n_publicado_tabela_4_2 = NA_integer_, diferenca = NA_integer_,
               status = "referencia_perfil_monografia")]
    comp <- data.table::rbindlist(list(comp, b25), fill = TRUE)
  }
  write_csv(comp, subdir("csv", "comparacao_tabela_4_2.csv"))

  # resumo_perdas_2025.csv
  if (has25) {
    f <- fluxo[fluxo$ano == 2025L & fluxo$universo == "A (figuras)"]
    rs <- f[, .(conceito, base_anual = n_e0_base, potencialmente_elegiveis = n_e3_forca,
                sem_raca = excl_e4_sem_raca, domicilio_invalido = excl_e6_domicilio_invalido,
                amostra_final = n_final, retencao_vs_base_pct = retencao_pct_base,
                retencao_vs_potenciais_pct = retencao_pct_potenciais,
                pop_final = pop_final)]
    cl <- clas[clas$ano == 2025L & clas$universo == "A (figuras)" &
                 clas$escopo == "potencialmente_elegiveis",
               .(conceito, renda_zero_original = n_zero_original,
                 renda_ausente_original = n_ausente_original,
                 renda_negativa_ou_invalida = n_negativo + n_nao_finito)]
    rs <- cl[rs, on = "conceito"]
    data.table::setorder(rs, conceito)
    write_csv(rs, subdir("csv", "resumo_perdas_2025.csv"))
  }
  if (!is.null(testes)) write_csv(testes, subdir("csv", "testes_consistencia.csv"))
  if (!is.null(fontes)) write_csv(fontes, subdir("csv", "fontes_utilizadas.csv"))

  gerar_relatorio(fluxo, clas, dom, testes, comp, anos, has25)
  if (has25) gerar_latex(fluxo, dom[dom$ano == 2025L, .(conceito, medida, valor)])
  nfalhas <- if (!is.null(testes)) sum(testes$status == "FALHOU") else 0L
  log_aud("Consolidacao concluida. Testes com FALHA: ", nfalhas, ".")
  invisible(list(fluxo = fluxo, testes = testes, comp = comp))
}

gerar_relatorio <- function(fluxo, clas, dom, testes, comp, anos, has25) {
  r25 <- if (has25) fluxo[fluxo$ano == 2025L & fluxo$universo == "A (figuras)"] else NULL
  cl25 <- if (has25) clas[clas$ano == 2025L & clas$universo == "A (figuras)" &
                            clas$escopo == "potencialmente_elegiveis"] else NULL
  dom25 <- if (has25) dom[dom$ano == 2025L & dom$conceito == "ETRPC"] else NULL
  pg <- function(m) if (is.null(dom25)) NA_real_ else
    dom25$valor[dom25$medida == m]

  sec4 <- ""
  if (has25) {
    tab1 <- md_dt(r25[, .(Conceito = conceito, Base = n_e0_base,
                          Demografica = n_e2_demografica, Forca = n_e3_forca,
                          Raca = n_e4_racial, Renda = n_e5_renda,
                          Domiciliar = n_e6_domiciliar, Final = n_final,
                          Retencao_pct = retencao_pct_base)],
                   fmt = list(Base = fmt_i, Demografica = fmt_i, Forca = fmt_i,
                              Raca = fmt_i, Renda = fmt_i, Domiciliar = fmt_i,
                              Final = fmt_i, Retencao_pct = function(v) fmt_p(v, 1)))
    tab2 <- md_dt(cl25[, .(Conceito = conceito, Potencialmente_elegiveis = n,
                           Zero_original = n_zero_original, Pct_zero = pct_zero_original,
                           Ausente_original = n_ausente_original,
                           Pct_ausente = pct_ausente_original,
                           Negativo_ou_infinito = n_negativo + n_nao_finito)],
                  fmt = list(Potencialmente_elegiveis = fmt_i, Zero_original = fmt_i,
                             Pct_zero = function(v) fmt_p(v, 1),
                             Ausente_original = fmt_i,
                             Pct_ausente = function(v) fmt_p(v, 1),
                             Negativo_ou_infinito = fmt_i))
    compm <- md_dt(comp[comp$status != "referencia_perfil_monografia",
      .(Conceito = conceito, Tabela_4_2 = n_publicado_tabela_4_2,
        Reproduzido = n_reproduzido, Pipeline = n_oficial_pipeline, Status = status)],
      fmt = list(Tabela_4_2 = fmt_i, Reproduzido = fmt_i, Pipeline = fmt_i))
    domtab <- md_dt(dom[dom$ano == 2025L, .(Conceito = conceito, Medida = medida,
                                            Valor = valor)],
                    fmt = list(Valor = fmt_i))
    inter <- sprintf(paste0(
      "Em 2025 (universo A), a retencao final sobre a base anual varia de %s%% (%s) ",
      "a %s%% (%s). Entre os potencialmente elegiveis, a maior perda de ETP/ETT e de ",
      "rendimentos originalmente ausentes, seguida dos zeros originais recodificados ",
      "para NA; na ETRPC, a causa dominante e a invalidacao domiciliar: %s domicilios ",
      "com moradores elegiveis foram invalidados (%s por adulto elegivel sem rendimento ",
      "positivo observado), afetando %s pessoas elegiveis, ao passo que %s pessoas ",
      "elegiveis pertencem a domicilios validos. As diferencas entre conceitos refletem ",
      "as regras de elegibilidade e de construcao documentadas; interpretacao ",
      "descritiva, sem atribuicao causal."),
      fmt_p(min(r25$retencao_pct_base)),
      r25$conceito[which.min(r25$retencao_pct_base)],
      fmt_p(max(r25$retencao_pct_base)),
      r25$conceito[which.max(r25$retencao_pct_base)],
      fmt_i(pg("invalidados_total")), fmt_i(pg("invalidados_adulto_sem_renda")),
      fmt_i(pg("pessoas_elegiveis_em_domicilios_invalidos")),
      fmt_i(pg("pessoas_elegiveis_em_domicilios_validos")))
    sec4 <- paste0(
      "## 4. Resultados — 2025, universo A (Tabela 4.2)\n\n", tab1, "\n\n",
      "### 4.1 Estados originais entre os potencialmente elegíveis\n\n", tab2, "\n\n",
      "### 4.2 Validação contra as contagens publicadas\n\n", compm, "\n\n",
      "### 4.3 Interpretação (descritiva)\n\n", inter, "\n\n",
      "## 6. Diagnóstico domiciliar — ETRPC × HTRPC (2025)\n\n", domtab, "\n\n")
  } else {
    sec4 <- paste0("## 4. Resultados — 2025\n\n",
      "2025 ainda não foi auditado; execute `Rscript scripts/auditoria_perdas_amostrais.R 2025`.\n\n")
  }

  ser <- fluxo[fluxo$universo == "A (figuras)" & fluxo$conceito %in% names(TABELA_4_2),
               .(ano, conceito, n_final)]
  serw <- data.table::dcast(ser, ano ~ conceito, value.var = "n_final")
  serm <- md_dt(serw, fmt = setNames(rep(list(fmt_i), ncol(serw) - 1L), names(serw)[-1]))
  rew <- data.table::dcast(fluxo[fluxo$universo == "A (figuras)" &
                                   fluxo$conceito %in% names(TABELA_4_2),
                                 .(ano, conceito, retencao_pct_base)],
                           ano ~ conceito, value.var = "retencao_pct_base")
  serm <- paste0(serm, "\n\nRetenção (% da base anual):\n\n",
                 md_dt(rew, fmt = setNames(rep(list(function(v) fmt_p(v, 1)),
                                               ncol(rew) - 1L), names(rew)[-1])))

  ntestes <- if (is.null(testes)) 0L else nrow(testes)
  nfalhas <- if (is.null(testes)) 0L else sum(testes$status == "FALHOU")
  txt <- paste0(
"# Auditoria quantitativa das perdas amostrais — PNAD Contínua 2012–2025\n\n",
"Monografia *Anatomia da Desigualdade Brasileira* — decomposição racial de Theil T e L.\n",
"Gerado automaticamente por `scripts/auditoria_perdas_amostrais.R` em ",
format(Sys.time(), "%Y-%m-%d %H:%M"), ".\n\n",
"## 1. Objetivo e escopo\n\n",
"Auditoria exclusivamente descritiva do fluxo de seleção amostral: identificar e ",
"mensurar, por ano, universo e conceito de rendimento, quantas observações são ",
"perdidas em cada etapa da construção dos conceitos e dos critérios de ",
"elegibilidade. Nenhuma regra metodológica foi alterada; nenhum resultado oficial ",
"foi modificado. Os critérios auditados são os efetivamente implementados em ",
"`PNAD_Taylor_Repo/R/` (`01_load_data.R`, `02_prepare.R`, `04_process.R`, ",
"`03_theil_taylor.R`); os Parquets são apenas lidos.\n\n",
"Universos: **A (figuras)** — 25–64 anos na força de trabalho; **B (monografia)** — ",
"trabalho 14+ (ETP/ETT/ETF), moradores elegíveis de todas as idades (EDTPC/HTRPC). ",
"A ETRPC **não é estimada** no perfil monografia (`concepts()` em `04_process.R`), ",
"portanto não é auditada no universo B.\n\n",
"## 2. Fontes e estados originais dos rendimentos\n\n",
"Parquets anuais `Data/Anual/Parquet Files/PNADC_<ano>_A<visita>.parquet` ",
"(A1 em 2012–2019 e 2022–2025; A5 em 2020–2021), gerados por ",
"`R/pipeline_desigualdade_novo_v1/03_importar_input_parquet.R`: cada valor ",
"originalmente igual a zero recebeu `flag_zero_original_<V>` = TRUE antes da ",
"recodificação zero→NA (`renda_limpa`). A auditoria reconstrói o estado original ",
"por linha: positivo atual ⇒ originalmente positivo; NA + flag TRUE ⇒ **zero ",
"original**; NA + flag FALSE ⇒ **ausente original**. Não há negativos nem não ",
"finitos nos Parquets atuais (`zeros_<ano>.csv`, `negativos_no_parquet = 0`); as ",
"variáveis VD* de rendimento do IBGE não admitem negativos por construção. Os ",
"zeros originais são conferidos, por variável, contra ",
"`PNAD_Taylor_Repo/outputs/auditoria/zeros_<ano>.csv`.\n\n",
"O arquivo `resumo_todas_decomposicoes.csv` citado no escopo **não existe** na ",
"árvore do projeto; os resultados utilizados pela monografia estão em ",
"`PNAD_Taylor_Repo/outputs/tabelas/decomposicoes_<ano>.csv` e ",
"`decomposicoes_todos_anos.csv`, usados como referência de reconciliação.\n\n",
"## 3. Etapas auditadas (atribuição sequencial)\n\n",
"- **E0** base anual (todas as pessoas do Parquet).\n",
"- **E1** estrutural: leitura estrita do pipeline (`read_year`) — peso positivo, ",
"UPA/Estrato presentes, chave individual única, quatro trimestres; violações ",
"**interrompem** a execução (asserts), não há exclusões silenciosas (E1 = E0).\n",
"- **E2** demográfica: faixa etária do universo e, nos conceitos domiciliares, ",
"elegibilidade V2005 ∈ 1:16 (morador elegível).\n",
"- **E3** força de trabalho (VD4001 = 1) — somente universo A.\n",
"- **E4** classificação racial válida (V2010: 1+3 Brancos, 2+4 Negros, 5 Indígenas; ",
"demais códigos/ausentes = sem raça válida, nunca redistribuídos).\n",
"- **E5** disponibilidade do rendimento (ETP/ETT/ETF/EDTPC): positivo e finito, ",
"com subcausas por estado original; conceitos construídos (ETRPC/HTRPC) passam ",
"direto à etapa domiciliar.\n",
"- **E6** construção domiciliar (ETRPC base ETT; HTRPC base habitual), causa ",
"dominante por prioridade: idade inválida de algum elegível > ausência de adulto ",
"14+ > adulto elegível sem rendimento positivo observado.\n",
"- **E7** residual (esperado zero); **E8** amostra final — deve reproduzir o `n` ",
"do pipeline e, em 2025 (universo A), a Tabela 4.2 da monografia.\n\n",
"Convenções documentadas: o pipeline testa raça e renda simultaneamente; a ordem ",
"sequencial raça→renda desta auditoria não altera totais, apenas a atribuição. ",
"Domicílios: regra exata do `prepare_year` (menores de 14 entram no denominador, ",
"sem renda zero imputada; falta de idade ou de renda de qualquer adulto elegível ",
"invalida o domicílio inteiro).\n\n",
sec4,
"### 6.1 Explicação quantitativa da diferença ETRPC × EDTPC\n\n",
"A ETRPC exige que **todos** os adultos elegíveis (14+) tenham ETT positivo ",
"observado — qualquer adulto sem rendimento observado invalida o domicílio ",
"inteiro —, enquanto a EDTPC usa o rendimento domiciliar per capita de todas as ",
"fontes (VD5002) produzido pelo IBGE. As causas estão quantificadas em ",
"`csv/auditoria_domiciliar_2025.csv`, com subcausas de adultos sem rendimento ",
"por estado original (zero/ausente), e a composição por número de adultos em ",
"`csv/distribuicao_adultos_domicilios_2025.csv`.\n\n",
"## 5. Série temporal 2012–2025 — universo A\n\n", serm, "\n\n",
"Contagens por ano, etapas completas, universo B e populações expandidas: ",
"`csv/fluxo_amostral_2012_2025.csv`. Mudanças entre anos (inclusive 2020–2021, ",
"visita A5, e 2022) são **diferenças descritivas**; a auditoria não faz ",
"atribuição causal.\n\n",
"## 7. Testes automáticos de consistência\n\n",
sprintf("Verificações executadas: **%s**; falhas: **%s**. Detalhe em ",
        fmt_i(ntestes), fmt_i(nfalhas)),
"`csv/testes_consistencia.csv`. Cobrem: identidade do fluxo (E0 − exclusões = ",
"final); rendimento final estritamente positivo; paridade dos zeros originais ",
"com `zeros_<ano>.csv`; reconstrução domiciliar idêntica ao pipeline (valores e ",
"padrão de NA, tolerância 1e-10); `n` final igual ao de `decomposicoes_<ano>.csv` ",
"(ambos os perfis, todos os anos); reprodução da Tabela 4.2 (2025, universo A); ",
"chave individual sem duplicações; recortes raciais somando o total.\n\n",
if (nfalhas > 0) paste0("**ATENÇÃO: ", fmt_i(nfalhas),
  " verificação(ões) com FALHA** — a auditoria NÃO deve ser tratada como validada ",
  "antes da investigação registrada em `csv/testes_consistencia.csv`.\n\n") else
  "Todas as verificações foram aprovadas.\n\n",
"## 8. Limitações\n\n",
"- Estados originais dependem das `flag_zero_original_*` (completude confirmada ",
"em `zeros_<ano>.csv`, `flag_original_completa = TRUE`). Hipotéticos negativos ",
"originais seriam indistinguíveis de ausências originais; VD* não admitem ",
"negativos e `negativos_no_parquet = 0` em todos os anos.\n",
"- ETRPC inexistente no perfil monografia: nenhuma contagem B/ETRPC é produzida.\n",
"- Percentuais ponderados usam V1032 (pessoa); denominadores explícitos: base ",
"anual (`pop_e0`) e amostra final (`pop_final`) por combinação.\n",
"- Recortes com n < 30 estão sinalizados (`aviso_baixa_cobertura`), sem supressão ",
"de valores.\n",
"- A atribuição sequencial é convenção da auditoria (raça antes de renda; no ",
"universo A domiciliar, faixa antes de elegibilidade); totais não dependem dela.\n\n",
"## 9. Arquivos produzidos\n\n",
"- `csv/fluxo_amostral_2012_2025.csv` — contagens, exclusões, subcausas, ",
"populações expandidas, retenção e `n_oficial_pipeline`, por ano × universo × ",
"conceito (formato largo, etapas em colunas).\n",
"- `csv/classificacao_rendimentos_2012_2025.csv` — estados originais por escopo ",
"(base total e potencialmente elegíveis).\n",
"- `csv/exclusoes_multiplos_motivos.csv` — condições independentes sobrepostas ",
"(não somáveis).\n",
"- `csv/auditoria_domiciliar_2025.csv`, ",
"`csv/distribuicao_adultos_domicilios_2025.csv`.\n",
"- `csv/comparacao_tabela_4_2.csv`, `csv/resumo_perdas_2025.csv`, ",
"`csv/amostra_final_recortes_2025.csv` (raça, sexo, UF).\n",
"- `csv/testes_consistencia.csv`, `csv/fontes_utilizadas.csv` (Parquet, bytes, ",
"md5, visita por ano).\n",
"- `relatorios/RELATORIO_AUDITORIA_PERDAS.md`, `latex/TABELAS_APENDICE_B.tex`.\n",
"- Intermediários por ano em `csv/partes/`; logs de sessão em `logs/`.\n\n",
"## 10. Preservação e reprodutibilidade\n\n",
"Execução: `Rscript scripts/auditoria_perdas_amostrais.R [anos|relatorios]`. ",
"Grava exclusivamente em `outputs/auditoria_perdas_amostrais/`. **Nenhum** script ",
"da pasta `R/` do projeto ou do pacote modular, Parquet, tabela, gráfico ou ",
"resultado oficial foi alterado; os microdados são apenas lidos pelo mesmo ",
"`read_year()` do pipeline. Pacotes: `data.table`, `arrow`, `readxl`.\n")
  con <- file(subdir("relatorios", "RELATORIO_AUDITORIA_PERDAS.md"), encoding = "UTF-8")
  writeLines(txt, con); close(con)
  log_aud("Relatorio gravado: relatorios/RELATORIO_AUDITORIA_PERDAS.md")
}

gerar_latex <- function(fluxo, dom25) {
  r25 <- fluxo[fluxo$ano == 2025L & fluxo$universo == "A (figuras)"]
  ser <- fluxo[fluxo$universo == "A (figuras)" & fluxo$conceito %in% names(TABELA_4_2)]
  esc <- function(s) gsub("&", "\\\\&", s)
  num <- fmt_i
  b1 <- r25[, .(Conceito = conceito, Potencialmente_elegiveis = n_e3_forca,
                Sem_raca = excl_e4_sem_raca, Zero_original = e5_zero_original,
                Ausente_original = e5_ausente_original,
                Outros_rendimento = excl_e5_sem_renda_positiva -
                  e5_zero_original - e5_ausente_original,
                Domicilio_invalido = excl_e6_domicilio_invalido,
                Amostra_final = n_final, Retencao_pct = retencao_pct_potenciais)]
  tab_b1 <- paste0(
    "\\begin{table}[!htbp]\n\\centering\n\\caption{Perdas amostrais por conceito de rendimento efetivo -- 2025, universo de 25 a 64 anos na força de trabalho}\n",
    "\\label{tab:apendiceB_perdas_2025}\n\\footnotesize\n",
    "\\begin{tabular}{lrrrrrrrr}\n\\toprule\n",
    "Conceito & Pot.\\ elegíveis & Sem raça & Zero orig. & Ausente orig. & Outros rend. & Dom.\\ inválido & Final & Ret.\\ (\\%) \\\\\n\\midrule\n")
  for (i in seq_len(nrow(b1))) {
    tab_b1 <- paste0(tab_b1, b1$Conceito[i], " & ",
      num(b1$Potencialmente_elegiveis[i]), " & ", num(b1$Sem_raca[i]), " & ",
      num(b1$Zero_original[i]), " & ", num(b1$Ausente_original[i]), " & ",
      num(b1$Outros_rendimento[i]), " & ", num(b1$Domicilio_invalido[i]), " & ",
      num(b1$Amostra_final[i]), " & ", fmt_p(b1$Retencao_pct[i], 1), " \\\\\n")
  }
  tab_b1 <- paste0(tab_b1, "\\bottomrule\n\\end{tabular}\n\n",
    "\\begin{minipage}{\\linewidth}\\footnotesize\n",
    "\\textbf{Fonte:} PNAD Contínua -- IBGE; microdados anuais de 2025 (visita A1); cálculos da auditoria amostral.\n",
    "\\textbf{Nota:} atribuição sequencial na primeira etapa de saída; potencialmente elegíveis = após faixa etária e força de trabalho. ``Zero orig.'' e ``Ausente orig.'' referem-se ao estado do rendimento no arquivo original (os zeros foram recodificados para ausente pelo pipeline). ``Outros rend.'' agrupa negativos, não finitos e estados indeterminados. A ETRPC é construída no domicílio: perdas por invalidação domiciliar integram a coluna ``Dom.\\ inválido''. Critérios de elegibilidade diferem entre conceitos; retenção sobre os potencialmente elegíveis. Contagens amostrais não ponderadas.\n",
    "\\end{minipage}\n\\end{table}\n\n")
  serw <- data.table::dcast(ser[, .(ano, conceito, n_final)], ano ~ conceito,
                            value.var = "n_final")
  tab_b2 <- paste0(
    "\\begin{table}[!htbp]\n\\centering\n\\caption{Amostra final por ano e conceito -- universo de 25 a 64 anos na força de trabalho, 2012--2025}\n",
    "\\label{tab:apendiceB_serie_n}\n\\footnotesize\n",
    "\\begin{tabular}{rrrrrr}\n\\toprule\n",
    "Ano & ETP & ETT & ETF & ETRPC & EDTPC \\\\\n\\midrule\n")
  for (i in seq_len(nrow(serw)))
    tab_b2 <- paste0(tab_b2, serw$ano[i], " & ", num(serw$ETP[i]), " & ",
      num(serw$ETT[i]), " & ", num(serw$ETF[i]), " & ", num(serw$ETRPC[i]), " & ",
      num(serw$EDTPC[i]), " \\\\\n")
  tab_b2 <- paste0(tab_b2, "\\bottomrule\n\\end{tabular}\n\n",
    "\\begin{minipage}{\\linewidth}\\footnotesize\n",
    "\\textbf{Fonte:} PNAD Contínua -- IBGE (visita A1 em 2012--2019 e 2022--2025; A5 em 2020--2021); cálculos da auditoria amostral.\n",
    "\\textbf{Nota:} contagens amostrais não ponderadas; diferenças entre anos são descritivas.\n",
    "\\end{minipage}\n\\end{table}\n\n")
  rew <- data.table::dcast(ser[, .(ano, conceito, retencao_pct_base)],
                           ano ~ conceito, value.var = "retencao_pct_base")
  tab_b3 <- paste0(
    "\\begin{table}[!htbp]\n\\centering\n\\caption{Retenção amostral sobre a base anual (\\%), por ano e conceito}\n",
    "\\label{tab:apendiceB_retencao}\n\\footnotesize\n",
    "\\begin{tabular}{rrrrrr}\n\\toprule\n",
    "Ano & ETP & ETT & ETF & ETRPC & EDTPC \\\\\n\\midrule\n")
  for (i in seq_len(nrow(rew)))
    tab_b3 <- paste0(tab_b3, rew$ano[i], " & ",
      paste(vapply(c("ETP", "ETT", "ETF", "ETRPC", "EDTPC"),
                   function(cc) fmt_p(rew[[cc]][i], 1), character(1)),
            collapse = " & "), " \\\\\n")
  tab_b3 <- paste0(tab_b3, "\\bottomrule\n\\end{tabular}\n\n",
    "\\begin{minipage}{\\linewidth}\\footnotesize\n",
    "\\textbf{Fonte:} PNAD Contínua -- IBGE; cálculos da auditoria amostral.\n",
    "\\textbf{Nota:} retenção = amostra final / total de pessoas no Parquet anual. Percentuais ponderados (V1032) disponíveis no CSV da auditoria.\n",
    "\\end{minipage}\n\\end{table}\n\n")
  comp <- data.table::fread(subdir("csv", "comparacao_tabela_4_2.csv"), encoding = "UTF-8")
  comp2 <- comp[!is.na(comp$n_publicado_tabela_4_2)]
  tab_b4 <- paste0(
    "\\begin{table}[!htbp]\n\\centering\n\\caption{Validação das contagens reproduzidas pela auditoria em relação à Tabela 4.2 da monografia (2025)}\n",
    "\\label{tab:apendiceB_validacao}\n\\footnotesize\n",
    "\\begin{tabular}{lrrrl}\n\\toprule\n",
    "Conceito & Publicado & Reproduzido & Diferença & Situação \\\\\n\\midrule\n")
  for (i in seq_len(nrow(comp2)))
    tab_b4 <- paste0(tab_b4, esc(comp2$conceito[i]), " & ",
      num(comp2$n_publicado_tabela_4_2[i]), " & ", num(comp2$n_reproduzido[i]), " & ",
      num(comp2$diferenca[i]), " & ",
      ifelse(comp2$diferenca[i] == 0L, "idêntico", "DIVERGENTE"), " \\\\\n")
  tab_b4 <- paste0(tab_b4, "\\bottomrule\n\\end{tabular}\n\n",
    "\\begin{minipage}{\\linewidth}\\footnotesize\n",
    "\\textbf{Fonte:} Tabela 4.2 da monografia; reprodução independente da auditoria amostral.\n",
    "\\textbf{Nota:} mesma elegibilidade do perfil de figuras: 25--64 anos, força de trabalho, raça válida, rendimento estritamente positivo e, na ETRPC, domicílio válido.\n",
    "\\end{minipage}\n\\end{table}\n\n")
  de <- dom25[dom25$conceito == "ETRPC"]
  dv <- function(m) num(de$valor[de$medida == m])
  tab_b5 <- paste0(
    "\\begin{table}[!htbp]\n\\centering\n\\caption{Auditoria domiciliar da ETRPC -- 2025}\n",
    "\\label{tab:apendiceB_domiciliar}\n\\footnotesize\n",
    "\\begin{tabular}{lr}\n\\toprule\n", "Medida & Valor \\\\\n\\midrule\n",
    "Domicílios com moradores elegíveis & ", dv("domicilios_com_morador_elegivel"), " \\\\\n",
    "Com idade válida de todos os elegíveis & ", dv("com_idade_valida"), " \\\\\n",
    "Com ao menos um adulto de 14 anos ou mais & ", dv("com_adulto_14_mais"), " \\\\\n",
    "Válidos para o cálculo da ETRPC & ", dv("validos_construcao"), " \\\\\n",
    "Invalidados por idade & ", dv("invalidados_idade"), " \\\\\n",
    "Invalidados por ausência de adulto & ", dv("invalidados_sem_adulto"), " \\\\\n",
    "Invalidados por adulto sem rendimento & ", dv("invalidados_adulto_sem_renda"), " \\\\\n",
    "Pessoas elegíveis em domicílios válidos & ", dv("pessoas_elegiveis_em_domicilios_validos"), " \\\\\n",
    "Pessoas elegíveis em domicílios invalidados & ", dv("pessoas_elegiveis_em_domicilios_invalidos"), " \\\\\n",
    "\\bottomrule\n\\end{tabular}\n\n",
    "\\begin{minipage}{\\linewidth}\\footnotesize\n",
    "\\textbf{Fonte:} PNAD Contínua -- IBGE; cálculos da auditoria amostral.\n",
    "\\textbf{Nota:} regra do pipeline, sem imputação de renda zero: a ETRPC fica ausente para o domicílio inteiro quando falta idade de qualquer morador elegível, não há adulto de 14 anos ou mais, ou algum adulto elegível não possui rendimento efetivo de todos os trabalhos positivo e observado. Causas atribuídas por prioridade idade > ausência de adulto > rendimento; subcausas e distribuição do número de adultos por domicílio nos CSVs da auditoria.\n",
    "\\end{minipage}\n\\end{table}\n\n")
  f <- r25
  txt <- paste0(
"% ===========================================================================\n",
"% TABELAS DO APÊNDICE B — Auditoria quantitativa das perdas amostrais\n",
"% Projeto TCC_PNAD_2026 — gerado automaticamente por scripts/auditoria_perdas_amostrais.R\n",
"% NÃO inserir na monografia sem revisão. Requer \\usepackage{booktabs}.\n",
"% Incluir com \\input{TABELAS_APENDICE_B.tex} após o preâmbulo.\n",
"% ===========================================================================\n\n",
tab_b1, tab_b2, tab_b3, tab_b4, tab_b5,
"% ---------------------------------------------------------------------------\n",
"% Parágrafo interpretativo (rascunho para revisão; contagens de 2025, universo A):\n%\n",
"% Em 2025, a retenção final sobre a base anual varia de ",
fmt_p(min(f$retencao_pct_base)), "\\% (", f$conceito[which.min(f$retencao_pct_base)],
") a ", fmt_p(max(f$retencao_pct_base)), "\\% (",
f$conceito[which.max(f$retencao_pct_base)], "). Entre os potencialmente elegíveis,\n",
"% dominam, em ETP/ETT, os rendimentos originalmente ausentes; na ETRPC, a invalidação\n",
"% domiciliar por adulto elegível sem rendimento positivo observado é a causa dominante,\n",
"% explicando a amostra substancialmente menor que a da EDTPC, cujo valor domiciliar\n",
"% per capita (VD5002) é produzido pelo IBGE. Interpretação descritiva, sem atribuição\n",
"% causal.\n")
  con <- file(subdir("latex", "TABELAS_APENDICE_B.tex"), encoding = "UTF-8")
  writeLines(txt, con); close(con)
  log_aud("LaTeX gravado: latex/TABELAS_APENDICE_B.tex")
}

# --- execucao ---------------------------------------------------------------------
falha_fatal <- character()
if (length(years_req)) {
  for (year in years_req) {
    res <- tryCatch(auditar_ano(year, config), error = function(e) e)
    if (inherits(res, "error")) {
      log_aud("ERRO no ano ", year, ": ", conditionMessage(res))
      falha_fatal <- c(falha_fatal, paste0(year, ": ", conditionMessage(res)))
    }
    gc(verbose = FALSE)
  }
}
fin <- consolidar()
if (length(falha_fatal))
  stop("Auditoria concluida com ERROS por ano: ", paste(falha_fatal, collapse = " | "),
       call. = FALSE)
if (!is.null(fin$testes) && sum(fin$testes$status == "FALHOU") > 0L)
  log_aud("ATENCAO: testes com FALHA registrados em csv/testes_consistencia.csv.")
log_aud("Auditoria finalizada. Produtos em ", normalizePath(aud_root, winslash = "/"), ".")
