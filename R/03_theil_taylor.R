# ETAPA 3: decomposicao exata e VARIANCIA POR LINEARIZACAO DE TAYLOR.
#
# Os indices sao funcoes suaves de totais HT por grupo:
# W_g = soma w_i; S_g = soma w_i*y_i;
# Q_g = soma w_i*y_i*log(y_i); H_g = soma w_i*log(y_i).
#
# Theil T: T = Q/S - log(S/W)
# T_dentro = [Q - soma S_g log(S_g/W_g)]/S
# T_entre = T - T_dentro.
#
# Theil L: L = log(S/W) - H/W
# L_dentro = [soma W_g log(S_g/W_g) - H]/W
# L_entre = L - L_dentro.
#
# Gradientes analiticos G avaliados nos totais estimados:
# V(T, dentro, entre, share) ~= G' V(totais HT) G.
# V(totais HT) e estimada pelo pacote survey usando UPA, estrato e peso.
# NAO usa reamostragem bootstrap; NAO supoe independencia entre componentes.

moment_indices_and_gradients <- function(theta) {
  assert(length(theta) %% 4L == 0L, "Momentos devem ser (Wg,Sg,Qg,Hg) por grupo.")
  k <- length(theta) / 4L
  a <- matrix(as.numeric(theta), nrow = k, ncol = 4L, byrow = TRUE,
              dimnames = list(NULL, c("W", "S", "Q", "H")))
  wg <- a[, "W"]; sg <- a[, "S"]; qg <- a[, "Q"]; hg <- a[, "H"]
  assert(all(is.finite(a)) && all(wg > 0) && all(sg > 0),
         "Momentos nao validos para um ou mais grupos.")
  W <- sum(wg); S <- sum(sg); Q <- sum(qg); H <- sum(hg)
  mu <- S / W
  assert(is.finite(mu) && mu > 0, "Renda media nao positiva.")
  log_mu_g <- log(sg / wg)
  t <- Q / S - log(mu)
  t_in <- (Q - sum(sg * log_mu_g)) / S
  l <- log(mu) - H / W
  l_in <- (sum(wg * log_mu_g) - H) / W
  # Tres vetores: componentes T, L e seus gradientes nas MESMAS coordenadas.
  n <- length(theta)
  dt <- dit <- dl <- dil <- numeric(n)
  for (j in seq_len(k)) {
    p <- ((j - 1L) * 4L + 1L):((j - 1L) * 4L + 4L)
    dt[p] <- c(1 / W, -Q / S^2 - 1 / S, 1 / S, 0)
    dit[p] <- c((sg[j]/wg[j])/S, -(log_mu_g[j] + 1 + t_in)/S, 1/S, 0)
    dl[p] <- c(-1/W + H/W^2, 1/S, 0, -1/W)
    dil[p] <- c((log_mu_g[j] - 1 - l_in)/W, wg[j]/(W*sg[j]), 0, -1/W)
  }
  make_table <- function(total, inside, g_total, g_inside) {
    # Parciais nao sao definidas quando o indice total e exatamente zero.
    share <- if (total > 1e-12) 100 * inside / total else NA_real_
    grad_share <- if (is.finite(share)) 100 * (g_inside/total - inside*g_total/total^2) else rep(NA_real_, n)
    values <- c(total = total, dentro = inside, entre = total - inside,
                parcela_dentro_pct = share,
                parcela_entre_pct = if (is.finite(share)) 100 - share else NA_real_)
    grads <- rbind(total = g_total, dentro = g_inside, entre = g_total - g_inside,
                   parcela_dentro_pct = grad_share, parcela_entre_pct = -grad_share)
    list(values = values, gradient = grads)
  }
  list(T = make_table(t, t_in, dt, dit), L = make_table(l, l_in, dl, dil),
       group = data.frame(Wg = wg, Sg = sg, renda_media = sg / wg,
                          Tg = qg/sg - log_mu_g, Lg = log_mu_g - hg/wg,
                          pg = wg/W, sg = sg/S))
}

make_design <- function(data, cfg) {
  require_packages("survey")
  # Estratos/UPAs originais nunca sao descartados antes da estimacao.
  survey::svydesign(ids = stats::as.formula(paste0("~", cfg$psu)),
     strata = stats::as.formula(paste0("~", cfg$stratification)),
     weights = stats::as.formula(paste0("~", cfg$weight)),
     data = as.data.frame(data), nest = TRUE)
}

taylor_decomposition <- function(design, income, groups, domain, year, rent, profile,
                                 domain_type = "Brasil", domain_name = "Brasil", cfg) {
  d <- design$variables
  assert(length(income) == nrow(d) && length(groups) == nrow(d) && length(domain) == nrow(d),
         "Vetores renda/grupo/dominio nao alinhados ao plano amostral.")
  in_domain <- !is.na(domain) & domain
  good <- in_domain & all_positive(income) & !is.na(groups)
  n <- sum(good)
  miss_income <- sum(in_domain & !all_positive(income))
  miss_group <- sum(in_domain & all_positive(income) & is.na(groups))
  levels_here <- sort(unique(groups[good]))
  if (!length(levels_here)) return(NULL)
  ww <- d[[cfg$weight]][good]
  n_eff <- sum(ww)^2 / sum(ww^2)
  psus <- unique(paste(d[[cfg$stratification]][good], d[[cfg$psu]][good], sep = ":"))
  # Para cada grupo, a variavel HT vale 0 FORA do dominio. Esse procedimento
  # preserva o desenho COMPLETO ao estimar a variancia de totais do dominio.
  var_names <- character()
  for (j in seq_along(levels_here)) {
    idx <- good & groups == levels_here[j]
    yj <- numeric(nrow(d)); yj[idx] <- income[idx]
    prefix <- paste0("M", j, "_")
    vars <- c(paste0(prefix,"W"),paste0(prefix,"S"),paste0(prefix,"Q"),paste0(prefix,"H"))
    # Momentos logaritmicos: log(y) EXATO para TODO y > 0.
    # Fora do dominio, o momento e zero (nao avaliamos log(0)).
    # Nunca aplicar pmax(y, 1): isso distorce rendas positivas menores que 1.
    log_yj <- numeric(nrow(d))
    log_yj[idx] <- log(yj[idx])
    design$variables[[vars[1L]]] <- as.numeric(idx)
    design$variables[[vars[2L]]] <- yj
    design$variables[[vars[3L]]] <- yj * log_yj
    design$variables[[vars[4L]]] <- log_yj
    var_names <- c(var_names, vars)
  }
  form <- stats::reformulate(var_names)
  # O erro-padrao pode ser nao identificavel em dominios pequenos. Pontuais
  # matematicamente calculaveis devem continuar publicados com advertencia.
  est <- tryCatch(survey::svytotal(form, design = design, na.rm = FALSE),
                  error = function(e) e)
  if (inherits(est, "error")) {
    # Variancia nao identificavel nao autoriza descartar a estimativa pontual.
    theta <- vapply(var_names, function(v) sum(d[[cfg$weight]] * design$variables[[v]]), 0.0)
    V <- NULL
    variance_issue <- paste("svytotal:", conditionMessage(est))
  } else {
    theta <- as.numeric(stats::coef(est))
    V <- tryCatch(stats::vcov(est), error = function(e) NULL)
    variance_issue <- if (is.null(V)) "vcov indisponivel" else
      if (!all(is.finite(V))) "vcov contem NA/Inf; conferir estratos e UPAs" else ""
  }
  calc <- moment_indices_and_gradients(theta)
  results <- list()
  for (type in c("T", "L")) {
    z <- calc[[type]]
    for (indicator in names(z$values)) {
      val <- unname(z$values[[indicator]])
      gg <- as.numeric(z$gradient[indicator, ])
      eligible_se <- n >= 2L && length(psus) >= 2L && all(is.finite(gg)) &&
                     !is.null(V) && all(is.finite(V)) && nrow(V) == length(gg)
      se <- if (eligible_se) {
        vv <- drop(t(gg) %*% V %*% gg)
        if (is.finite(vv) && vv >= -1e-12) sqrt(max(vv, 0)) else NA_real_
      } else NA_real_
      note <- c(if (n < 30L) "amostra_menor_30",
                if (n_eff < 30) "Kish_menor_30",
                if (length(psus) < 2L) "PSUs_contribuintes_insuficientes",
                if (!is.finite(se)) "EP_nao_identificavel",
                if (nzchar(variance_issue)) variance_issue)
      crit <- 1.95996398454005
      results[[length(results) + 1L]] <- data.frame(
        ano = year, perfil = profile, renda = rent, dominio = domain_type,
        painel = domain_name, grupo_base = "raca3",
        tipo = type, indicador = indicator, valor = val, EP = se,
        IC95_inf = if (is.finite(se)) val - crit * se else NA_real_,
        IC95_sup = if (is.finite(se)) val + crit * se else NA_real_,
        n = n, n_efetivo_Kish = n_eff, n_UPAs = length(psus),
        n_grupos = length(levels_here), grupos_presentes = paste(levels_here, collapse = ";"),
        n_sem_renda_positiva = miss_income, n_sem_grupo = miss_group,
        metodo_EP = paste0("Taylor: gradiente analitico de totais HT; survey/UPA/Estrato; lonely_psu=", cfg$lonely_psu),
        status_EP = if (is.finite(se)) "calculado" else "nao_identificavel",
        avisos = paste(unique(note), collapse = ";"), stringsAsFactors = FALSE)
    }
  }
  list(summary = data.table::rbindlist(results), group_details =
    data.table::data.table(ano = year, perfil = profile, renda = rent,
      dominio = domain_type, painel = domain_name, grupo = levels_here, calc$group))
}

# PARCELAS INTRAGRUPO POR GRUPO (21/11/2026). A identidade exata
# T_dentro = soma_g s_g*T_g e L_dentro = soma_g p_g*L_g permite abrir o
# componente `dentro` em uma parcela por grupo:
#   Theil T: C_g = (Q_g - S_g*ln(S_g/W_g)) / S   (pondera renda, s_g)
#   Theil L: D_g = (W_g*ln(S_g/W_g) - H_g) / W   (pondera populacao, p_g)
# A soma dos gradientes das parcelas reproduz EXATAMENTE o gradiente de
# T_dentro (resp. L_dentro) ja publicado em docs/FORMULAS_TAYLOR.md; as
# coordenadas dos DEMAIS grupos entram pelos denominadores globais S e W.
# Analogamente a make_table, parcela_grupo_pct = 100*C_g/T (resp. 100*D_g/L)
# nao e definida quando o indice total e (quase) zero.

group_inside_contributions <- function(theta) {
  assert(length(theta) %% 4L == 0L, "Momentos devem ser (Wg,Sg,Qg,Hg) por grupo.")
  k <- length(theta) %/% 4L
  a <- matrix(as.numeric(theta), nrow = k, ncol = 4L, byrow = TRUE,
              dimnames = list(NULL, c("W", "S", "Q", "H")))
  wg <- a[, "W"]; sg <- a[, "S"]; qg <- a[, "Q"]; hg <- a[, "H"]
  assert(all(is.finite(a)) && all(wg > 0) && all(sg > 0),
         "Momentos nao validos para um ou mais grupos.")
  W <- sum(wg); S <- sum(sg); Q <- sum(qg); H <- sum(hg)
  mu <- S / W
  assert(is.finite(mu) && mu > 0, "Renda media nao positiva.")
  log_mu_g <- log(sg / wg)
  t <- Q / S - log(mu)
  l <- log(mu) - H / W
  n <- length(theta)
  Wi <- seq.int(1L, n, by = 4L); Si <- seq.int(2L, n, by = 4L)
  Qi <- seq.int(3L, n, by = 4L); Hi <- seq.int(4L, n, by = 4L)
  # Gradientes dos indices TOTAIS (identicos aos de moment_indices_and_gradients).
  dt <- numeric(n); dl <- numeric(n)
  for (j in seq_len(k)) {
    p <- ((j - 1L) * 4L + 1L):((j - 1L) * 4L + 4L)
    dt[p] <- c(1 / W, -Q / S^2 - 1 / S, 1 / S, 0)
    dl[p] <- c(-1 / W + H / W^2, 1 / S, 0, -1 / W)
  }
  cg <- (qg - sg * log_mu_g) / S   # parcela T do grupo (pontos do indice)
  dg <- (wg * log_mu_g - hg) / W   # parcela L do grupo (pontos do indice)
  # Gradientes por grupo: linha j e a derivada da parcela do grupo j em todo
  # o vetor de momentos (W_1..W_k, S_1..S_k, ...). Termos cruzados: em T, o
  # denominador global S atinge TODAS as coordenadas S_m; em L, o denominador
  # global W atinge TODAS as coordenadas W_m.
  gt <- matrix(0, nrow = k, ncol = n)
  gl <- matrix(0, nrow = k, ncol = n)
  for (j in seq_len(k)) {
    gt[j, Si] <- -cg[j] / S
    gt[j, Wi[j]] <- sg[j] / (wg[j] * S)
    gt[j, Si[j]] <- gt[j, Si[j]] - (log_mu_g[j] + 1) / S
    gt[j, Qi[j]] <- 1 / S
    gl[j, Wi] <- -dg[j] / W
    gl[j, Wi[j]] <- gl[j, Wi[j]] + (log_mu_g[j] - 1) / W
    gl[j, Si[j]] <- wg[j] / (W * sg[j])
    gl[j, Hi[j]] <- -1 / W
  }
  make_pct <- function(v, g, total, g_total) {
    if (!is.finite(total) || total <= 1e-12)
      return(list(val = rep(NA_real_, k), grad = matrix(NA_real_, nrow = k, ncol = n)))
    list(val = 100 * v / total,
         grad = 100 * (g / total - tcrossprod(v, g_total) / total^2))
  }
  pT <- make_pct(cg, gt, t, dt)
  pL <- make_pct(dg, gl, l, dl)
  list(T = list(parcela = cg, gradiente = gt, pct = pT$val, grad_pct = pT$grad,
                total = t, dentro = sum(cg)),
       L = list(parcela = dg, gradiente = gl, pct = pL$val, grad_pct = pL$grad,
                total = l, dentro = sum(dg)),
       n_grupos = k)
}

# Estimativa (ponto + EP de Taylor) das parcelas intragrupo POR GRUPO. Espelha
# taylor_decomposition: mesmos momentos HT, mesma matriz V do svytotal, mesmas
# regras de EP/avisos/IC95. Diferenca: publica uma linha por grupo com os
# indicadores `dentro_grupo` (pontos do indice) e `parcela_grupo_pct`
# (percentual do indice total). Funcao usada pela execucao ISOLADA
# parcelas_intragrupo.R; run.R continua emitindo SOMENTE as linhas oficiais
# (total/dentro/entre/parcelas agregadas) sem qualquer alteracao.

taylor_group_parcels <- function(design, income, groups, domain, year, rent, profile,
                                 domain_type = "Brasil", domain_name = "Brasil", cfg) {
  d <- design$variables
  assert(length(income) == nrow(d) && length(groups) == nrow(d) && length(domain) == nrow(d),
         "Vetores renda/grupo/dominio nao alinhados ao plano amostral.")
  in_domain <- !is.na(domain) & domain
  good <- in_domain & all_positive(income) & !is.na(groups)
  n <- sum(good)
  miss_income <- sum(in_domain & !all_positive(income))
  miss_group <- sum(in_domain & all_positive(income) & is.na(groups))
  levels_here <- sort(unique(groups[good]))
  if (!length(levels_here)) return(NULL)
  ww <- d[[cfg$weight]][good]
  n_eff <- sum(ww)^2 / sum(ww^2)
  psus <- unique(paste(d[[cfg$stratification]][good], d[[cfg$psu]][good], sep = ":"))
  var_names <- character()
  for (j in seq_along(levels_here)) {
    idx <- good & groups == levels_here[j]
    yj <- numeric(nrow(d)); yj[idx] <- income[idx]
    prefix <- paste0("M", j, "_")
    vars <- c(paste0(prefix,"W"),paste0(prefix,"S"),paste0(prefix,"Q"),paste0(prefix,"H"))
    log_yj <- numeric(nrow(d))
    log_yj[idx] <- log(yj[idx])
    design$variables[[vars[1L]]] <- as.numeric(idx)
    design$variables[[vars[2L]]] <- yj
    design$variables[[vars[3L]]] <- yj * log_yj
    design$variables[[vars[4L]]] <- log_yj
    var_names <- c(var_names, vars)
  }
  form <- stats::reformulate(var_names)
  est <- tryCatch(survey::svytotal(form, design = design, na.rm = FALSE),
                  error = function(e) e)
  if (inherits(est, "error")) {
    theta <- vapply(var_names, function(v) sum(d[[cfg$weight]] * design$variables[[v]]), 0.0)
    V <- NULL
    variance_issue <- paste("svytotal:", conditionMessage(est))
  } else {
    theta <- as.numeric(stats::coef(est))
    V <- tryCatch(stats::vcov(est), error = function(e) NULL)
    variance_issue <- if (is.null(V)) "vcov indisponivel" else
      if (!all(is.finite(V))) "vcov contem NA/Inf; conferir estratos e UPAs" else ""
  }
  calc <- group_inside_contributions(theta)
  results <- list()
  for (type in c("T", "L")) {
    z <- calc[[type]]
    for (indicator in c("dentro_grupo", "parcela_grupo_pct")) {
      vals <- if (indicator == "dentro_grupo") z$parcela else z$pct
      grads <- if (indicator == "dentro_grupo") z$gradiente else z$grad_pct
      for (j in seq_along(levels_here)) {
        val <- unname(vals[j])
        gg <- as.numeric(grads[j, ])
        eligible_se <- n >= 2L && length(psus) >= 2L && all(is.finite(gg)) &&
                       !is.null(V) && all(is.finite(V)) && nrow(V) == length(gg)
        se <- if (eligible_se) {
          vv <- drop(t(gg) %*% V %*% gg)
          if (is.finite(vv) && vv >= -1e-12) sqrt(max(vv, 0)) else NA_real_
        } else NA_real_
        note <- c(if (n < 30L) "amostra_menor_30",
                  if (n_eff < 30) "Kish_menor_30",
                  if (length(psus) < 2L) "PSUs_contribuintes_insuficientes",
                  if (!is.finite(se)) "EP_nao_identificavel",
                  if (!is.finite(val)) "valor_nao_definido_indice_total_zero",
                  if (nzchar(variance_issue)) variance_issue)
        crit <- 1.95996398454005
        results[[length(results) + 1L]] <- data.frame(
          ano = year, perfil = profile, renda = rent, dominio = domain_type,
          painel = domain_name, grupo_base = "raca3", grupo = levels_here[j],
          tipo = type, indicador = indicator, valor = val, EP = se,
          IC95_inf = if (is.finite(se)) val - crit * se else NA_real_,
          IC95_sup = if (is.finite(se)) val + crit * se else NA_real_,
          n = n, n_efetivo_Kish = n_eff, n_UPAs = length(psus),
          n_grupos = length(levels_here), grupos_presentes = paste(levels_here, collapse = ";"),
          n_sem_renda_positiva = miss_income, n_sem_grupo = miss_group,
          metodo_EP = paste0("Taylor: gradiente analitico de totais HT; survey/UPA/Estrato; lonely_psu=", cfg$lonely_psu),
          status_EP = if (is.finite(se)) "calculado" else "nao_identificavel",
          avisos = paste(unique(note), collapse = ";"), stringsAsFactors = FALSE)
      }
    }
  }
  data.table::rbindlist(results)
}
