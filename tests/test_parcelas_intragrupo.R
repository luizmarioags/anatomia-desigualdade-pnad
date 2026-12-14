#!/usr/bin/env Rscript
# TESTES DAS PARCELAS INTRAGRUPO POR GRUPO (21/11/2026). Independente dos
# microdados: formulas, identidades, gradientes e integracao com o desenho
# survey. Parcela do grupo g: T -> s_g*T_g; L -> p_g*L_g (docs/FORMULAS_TAYLOR.md).
# Execucao isolada: Rscript tests/test_parcelas_intragrupo.R

if (!exists("log_info", inherits = TRUE)) {
  .args <- commandArgs(trailingOnly = FALSE)
  .sf <- grep("^--file=", .args, value = TRUE)
  .repo <- if (length(.sf)) {
    dirname(dirname(normalizePath(sub("^--file=", "", .sf[1L]), mustWork = TRUE)))
  } else if (file.exists("config/config.R")) {
    getwd()
  } else if (file.exists("../config/config.R")) {
    normalizePath("..", mustWork = TRUE)
  } else {
    stop("Execute a partir da raiz do repositorio.")
  }
  source(file.path(.repo, "config", "config.R"), local = FALSE)
  for (.f in c("00_utility.R", "01_load_data.R", "02_prepare.R", "03_theil_taylor.R"))
    source(file.path(.repo, "R", .f), local = FALSE, encoding = "UTF-8")
}
log_info("Iniciando testes das parcelas intragrupo por grupo...")
tol <- 1e-7

# --- casos sinteticos: 2 grupos (mesma base do run_synthetic_tests.R) --------
y <- c(100, 200, 300, 600, 900, 1200)
w <- c(1, 2, 4, 2, 1, 3)
g <- c(1, 1, 1, 2, 2, 2)
M <- unlist(lapply(1:2, function(j) {
  i <- which(g == j)
  c(sum(w[i]), sum(w[i] * y[i]), sum(w[i] * y[i] * log(y[i])), sum(w[i] * log(y[i])))
}))
res <- moment_indices_and_gradients(M)
par <- group_inside_contributions(M)

# 1) Identidade aditiva: soma das parcelas == componente dentro oficial.
stopifnot(abs(sum(par$T$parcela) - res$T$values[["dentro"]]) < tol)
stopifnot(abs(sum(par$L$parcela) - res$L$values[["dentro"]]) < tol)

# 2) Definicao economicamente esperada: parcela_g = s_g*T_g (T) e p_g*L_g (L).
stopifnot(max(abs(par$T$parcela - res$group$sg * res$group$Tg)) < tol)
stopifnot(max(abs(par$L$parcela - res$group$pg * res$group$Lg)) < tol)

# 3) Percentuais: soma das parcelas pct == parcela_dentro_pct oficial.
stopifnot(abs(sum(par$T$pct) - res$T$values[["parcela_dentro_pct"]]) < tol)
stopifnot(abs(sum(par$L$pct) - res$L$values[["parcela_dentro_pct"]]) < tol)
stopifnot(all(is.finite(par$T$pct)), all(is.finite(par$L$pct)))

# 4) Gradientes por grupo == diferencas centrais (todos os grupos e metricas).
gc_fun <- function(theta, type, ind, j)
  unname(group_inside_contributions(theta)[[type]][[ind]][j])
for (type in c("T", "L")) {
  z <- par[[type]]
  for (ind in c("parcela", "pct")) for (j in 1:2) {
    analytic <- as.numeric(if (ind == "parcela") z$gradiente[j, ] else z$grad_pct[j, ])
    numeric_grad <- vapply(seq_along(M), function(q) {
      h <- 1e-5 * max(1, abs(M[q]))
      plus <- M; minus <- M
      plus[q] <- plus[q] + h
      minus[q] <- minus[q] - h
      (gc_fun(plus, type, ind, j) - gc_fun(minus, type, ind, j)) / (2 * h)
    }, numeric(1))
    rel <- max(abs(analytic - numeric_grad)) / max(1e-8, max(abs(analytic)))
    stopifnot(rel < 2e-5)
  }
}

# 5) Consistencia algebrica com o motor oficial: a SOMA dos gradientes das
#    parcelas reproduz o gradiente de `dentro` e de `parcela_dentro_pct`.
stopifnot(max(abs(colSums(par$T$gradiente) - as.numeric(res$T$gradient["dentro", ]))) < tol)
stopifnot(max(abs(colSums(par$L$gradiente) - as.numeric(res$L$gradient["dentro", ]))) < tol)
stopifnot(max(abs(colSums(par$T$grad_pct) -
                  as.numeric(res$T$gradient["parcela_dentro_pct", ]))) < tol)
stopifnot(max(abs(colSums(par$L$grad_pct) -
                  as.numeric(res$L$gradient["parcela_dentro_pct", ]))) < tol)

# --- caso com 3 grupos desbalanceados (termos cruzados entre todos) ----------
y3 <- c(50, 120, 300, 480, 700, 1300, 2100, 90, 260)
w3 <- c(2, 1, 3, 2, 5, 1, 2, 7, 4)
g3 <- c(1, 1, 2, 2, 2, 3, 3, 1, 1)
M3 <- unlist(lapply(1:3, function(j) {
  i <- which(g3 == j)
  c(sum(w3[i]), sum(w3[i] * y3[i]), sum(w3[i] * y3[i] * log(y3[i])), sum(w3[i] * log(y3[i])))
}))
r3 <- moment_indices_and_gradients(M3)
p3 <- group_inside_contributions(M3)
stopifnot(abs(sum(p3$T$parcela) - r3$T$values[["dentro"]]) < tol)
stopifnot(abs(sum(p3$L$parcela) - r3$L$values[["dentro"]]) < tol)
stopifnot(max(abs(p3$T$parcela - r3$group$sg * r3$group$Tg)) < tol)
stopifnot(max(abs(p3$L$parcela - r3$group$pg * r3$group$Lg)) < tol)
stopifnot(max(abs(colSums(p3$T$gradiente) - as.numeric(r3$T$gradient["dentro", ]))) < tol)
stopifnot(max(abs(colSums(p3$L$gradiente) - as.numeric(r3$L$gradient["dentro", ]))) < tol)
stopifnot(max(abs(colSums(p3$T$grad_pct) -
                  as.numeric(r3$T$gradient["parcela_dentro_pct", ]))) < tol)
stopifnot(max(abs(colSums(p3$L$grad_pct) -
                  as.numeric(r3$L$gradient["parcela_dentro_pct", ]))) < tol)
for (type in c("T", "L")) {
  z <- p3[[type]]
  for (ind in c("parcela", "pct")) for (j in 1:3) {
    analytic <- as.numeric(if (ind == "parcela") z$gradiente[j, ] else z$grad_pct[j, ])
    numeric_grad <- vapply(seq_along(M3), function(q) {
      h <- 1e-5 * max(1, abs(M3[q]))
      plus <- M3; minus <- M3
      plus[q] <- plus[q] + h
      minus[q] <- minus[q] - h
      (gc_fun(plus, type, ind, j) - gc_fun(minus, type, ind, j)) / (2 * h)
    }, numeric(1))
    rel <- max(abs(analytic - numeric_grad)) / max(1e-8, max(abs(analytic)))
    stopifnot(rel < 2e-5)
  }
}

# --- rendas 0 < y < 1 entram nos logaritmos sem pmax(y,1) --------------------
y_small <- c(0.2, 0.5, 1.3, 2.0, 4.1, 7.0)
M_small <- unlist(lapply(1:2, function(j) {
  i <- which(g == j)
  c(sum(w[i]), sum(w[i] * y_small[i]),
    sum(w[i] * y_small[i] * log(y_small[i])), sum(w[i] * log(y_small[i])))
}))
rs <- moment_indices_and_gradients(M_small)
ps <- group_inside_contributions(M_small)
stopifnot(abs(sum(ps$T$parcela) - rs$T$values[["dentro"]]) < tol)
stopifnot(abs(sum(ps$L$parcela) - rs$L$values[["dentro"]]) < tol)
stopifnot(max(abs(ps$T$parcela - rs$group$sg * rs$group$Tg)) < tol)

# --- miniatura survey: integracao com o desenho (UPA/Estrato) ----------------
require_packages("survey")
test_parcels_miniature <- function(method) {
  d <- data.frame(Estrato = rep(1:2, each = 4), UPA = rep(rep(1:2, each = 2), 2),
    peso = c(2, 4, 3, 2, 5, 7, 1, 2), renda = c(100, 200, 400, 500, 300, 1000, 2000, 650),
    raca = c("Branca", "Preta", "Branca", "Preta", "Branca", "Preta", "Branca", "Preta"))
  mini_cfg <- list(psu = "UPA", stratification = "Estrato", weight = "peso",
                   lonely_psu = method)
  old_options <- options(survey.lonely.psu = method)
  on.exit(options(old_options), add = TRUE)
  full <- rep(TRUE, nrow(d))
  subsetok <- c(TRUE, FALSE, TRUE, TRUE, FALSE, TRUE, FALSE, FALSE)

  run_pair <- function(mask) {
    plan <- make_design(d, mini_cfg)
    of <- taylor_decomposition(plan, d$renda, d$raca, mask,
      year = 2025, rent = "TESTE", profile = "figuras", cfg = mini_cfg)
    plan2 <- make_design(d, mini_cfg)
    pj <- taylor_group_parcels(plan2, d$renda, d$raca, mask,
      year = 2025, rent = "TESTE", profile = "figuras", cfg = mini_cfg)
    list(of = of, pj = pj)
  }

  # Dominio completo: dois grupos, EP identificavel em todas as linhas.
  z <- run_pair(full)
  stopifnot(nrow(z$pj) == 2 * 2 * 2)  # 2 grupos x 2 tipos (T/L) x 2 indicadores
  base_cols <- c("ano", "perfil", "renda", "dominio", "painel", "grupo_base", "grupo",
                 "tipo", "indicador", "valor", "EP", "IC95_inf", "IC95_sup", "n",
                 "n_efetivo_Kish", "n_UPAs", "n_grupos", "grupos_presentes",
                 "n_sem_renda_positiva", "n_sem_grupo", "metodo_EP", "status_EP", "avisos")
  stopifnot(all(base_cols %in% names(z$pj)))
  # Soma por grupo == componente dentro oficial; pct == parcela_dentro_pct.
  of_d <- function(x, tipo) x$summary$valor[x$summary$tipo == tipo &
                                            x$summary$indicador == "dentro"]
  of_p <- function(x, tipo) x$summary$valor[x$summary$tipo == tipo &
                                            x$summary$indicador == "parcela_dentro_pct"]
  for (tipo in c("T", "L")) {
    sd <- z$pj[z$pj$tipo == tipo, ]
    soma_d <- sum(sd$valor[sd$indicador == "dentro_grupo"])
    soma_p <- sum(sd$valor[sd$indicador == "parcela_grupo_pct"])
    stopifnot(abs(soma_d - of_d(z, tipo)) < 1e-12, abs(soma_p - of_p(z, tipo)) < 1e-9)
    stopifnot(all(is.finite(sd$EP)), all(sd$status_EP == "calculado"))
    # EP de cada parcela deve ser nao negativo e os ICs, coerentes com a
    # regra normal 1,95996 SEM truncamento, como no motor oficial.
    ci <- sd[is.finite(sd$EP) & sd$EP >= 0, ]
    stopifnot(max(abs(ci$IC95_inf - (ci$valor - 1.95996398454005 * ci$EP))) < 1e-12,
              max(abs(ci$IC95_sup - (ci$valor + 1.95996398454005 * ci$EP))) < 1e-12)
  }
  # Texto de metodo e rastreabilidade identicos ao motor oficial.
  stopifnot(all(startsWith(z$pj$metodo_EP, "Taylor: gradiente analitico de totais HT; survey/UPA/Estrato")))
  stopifnot(all(endsWith(z$pj$metodo_EP, paste0("; lonely_psu=", method))))
  # Mesmo n, n_UPAs e aviso vazio do motor oficial no dominio completo.
  stopifnot(identical(unique(z$pj$n), unique(z$of$summary$n)),
            identical(unique(z$pj$n_UPAs), unique(z$of$summary$n_UPAs)))

  # Subdominio: momentos HT zerados fora da mascara; grupos reduzidos.
  # Mascara TRUE nas linhas 1,3,4,6 -> estratos/UPAs "1:1","1:2","2:1" (3 UPAs).
  zs <- run_pair(subsetok)
  stopifnot(unique(zs$pj$n) == 4L, unique(zs$pj$n_UPAs) == 3L)
  for (tipo in c("T", "L")) {
    sd <- zs$pj[zs$pj$tipo == tipo, ]
    soma_d <- sum(sd$valor[sd$indicador == "dentro_grupo"])
    soma_p <- sum(sd$valor[sd$indicador == "parcela_grupo_pct"])
    stopifnot(abs(soma_d - of_d(zs, tipo)) < 1e-12, abs(soma_p - of_p(zs, tipo)) < 1e-9)
  }
  invisible(TRUE)
}
stopifnot(config$lonely_psu %in% c("fail", "adjust", "average"))
test_parcels_miniature(config$lonely_psu)
rm(test_parcels_miniature)
log_info("Testes das parcelas intragrupo aprovados: identidades, s_g*T_g / p_g*L_g, gradientes (diferencas centrais) e integracao survey.")
