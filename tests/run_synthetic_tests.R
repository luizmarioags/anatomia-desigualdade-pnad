# Testes matematicos independentes dos microdados: executados ANTES da PNAD.
# Nao substituem teste com o desenho e o dicionario oficial dos microdados.
# Execucao isolada (Rscript tests/run_synthetic_tests.R): carrega config e
# modulos; dentro do run.R o bootstrap e inerte (log_info ja existe).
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
log_info("Iniciando testes sinteticos de decomposicao e gradientes...")
tol <- 1e-7
# Conferencia explicita da politica definitiva de visitas.
stopifnot(identical(unname(config$visits["2020"]), 5L))
stopifnot(identical(unname(config$visits["2021"]), 5L))
stopifnot(identical(unname(config$visits["2022"]), 1L))
stopifnot(identical(unname(config$visits["2023"]), 1L))
# Cobertura integral da politica de visitas: A1 em 2012-2019 e 2022-2025.
stopifnot(identical(unname(config$visits[as.character(2012:2019)]), rep(1L, 8L)))
stopifnot(identical(unname(config$visits[as.character(2022:2025)]), rep(1L, 4L)))
# Conversao de codigos textuais com zero a esquerda (regressao do bug de V2005):
# "01" vira 1; codigos nao numericos viram NA, nunca zero.
stopifnot(identical(as_int_code(c("01", "17", "19", NA_character_), "V2005"),
                    c(1L, 17L, 19L, NA_integer_)))
stopifnot(identical(as_int_code(c(1, 3, 17), "V2005"), c(1L, 3L, 17L)))
# Cada codigo de V2010 deve pertencer a exatamente um dos 3 grupos.
stopifnot(identical(
  agrupar_raca(c(1L, 2L, 3L, 4L, 5L, NA_integer_, 9L)),
  c("Brancos", "Negros", "Brancos", "Negros", "Indigenas", NA_character_, NA_character_)
))
stopifnot(is.na(clean_income(0)),is.na(clean_income(-10)),is.na(clean_income(NA_real_)))
stopifnot(identical(clean_income(100),100))

# Regressao do erro relatado pelo usuario (2012): Parquet com chaves textuais,
# deflator com inteiros, inclusive UF "35" e trimestre "01".
stopifnot(identical(integer_key_strict(factor(c("2012", "2022")),
                                     "Ano", "Teste"), c(2012L, 2022L)))
stopifnot(identical(integer_key_strict(c(" 2012 ", "2022"),
                                     "Ano", "Teste"), c(2012L, 2022L)))
raw_join <- data.table::data.table(Ano = c("2012", "2012"),
  Trimestre = factor(c("01", "02")), UF = c("35", "53"), id = 1:2)
fac_join <- data.table::data.table(Ano = c(2012L, 2012L),
  Trimestre = c(1L, 2L), UF = c(35L, 53L),
  CO2 = c(1.01, 1.02), CO2e = c(1.03, 1.04))
join_test <- join_deflators_strict(raw_join, fac_join, year = 2012L)
stopifnot(nrow(join_test) == nrow(raw_join))
stopifnot(identical(typeof(join_test$Ano), "integer"))
stopifnot(identical(typeof(join_test$Trimestre), "integer"))
stopifnot(identical(typeof(join_test$UF), "integer"))
stopifnot(identical(join_test$CO2[match(1:2, join_test$id)], c(1.01, 1.02)))
# Chaves duplicadas nunca podem multiplicar linhas em um merge.
bad_duplicates <- data.table::rbindlist(list(fac_join, fac_join[1L]))
stopifnot(inherits(try(join_deflators_strict(raw_join, bad_duplicates, 2012L),
                       silent = TRUE), "try-error"))
# Fator ausente: erro explicito, nunca insercao ficticia de deflator 1.
stopifnot(inherits(try(join_deflators_strict(raw_join, fac_join[1L], 2012L),
                       silent = TRUE), "try-error"))
# Identificador ano nao inteiro nao deve ser convertido silenciosamente.
stopifnot(inherits(try(integer_key_strict(c("2012", "2012x"), "Ano", "Teste"),
                       silent = TRUE), "try-error"))

# VD4011 pode vir como "01" e "09"; confirma conversao sem perder o grupo.
stopifnot(identical(suppressWarnings(as.integer(c("01","04","09","10",NA_character_))),
                    c(1L,4L,9L,10L,NA_integer_)))
# Dois grupos: nao equiponderados; valores variados.
y <- c(100,200,300,600,900,1200)
w <- c(1,2,4,2,1,3)
g <- c(1,1,1,2,2,2)
M <- unlist(lapply(1:2,function(j) {
 i <- which(g==j)
 c(sum(w[i]),sum(w[i]*y[i]),sum(w[i]*y[i]*log(y[i])),sum(w[i]*log(y[i])))
}))
res <- moment_indices_and_gradients(M)
mu <- weighted.mean(y,w)
t_direct <- sum(w*(y/mu)*log(y/mu))/sum(w)
l_direct <- sum(w*log(mu/y))/sum(w)
stopifnot(abs(res$T$values[["total"]]-t_direct)<tol)
stopifnot(abs(res$L$values[["total"]]-l_direct)<tol)
for (type in c("T","L")) {
 z <- res[[type]]$values
 stopifnot(abs(z[["total"]]-z[["dentro"]]-z[["entre"]])<tol)
 stopifnot(abs(z[["parcela_dentro_pct"]]+z[["parcela_entre_pct"]]-100)<tol)
}
# Verifica gradiente de TODAS as parcelas pelo metodo de diferencas centrais.
for (type in c("T","L")) for (metric in names(res[[type]]$values)) {
 analytic <- as.numeric(res[[type]]$gradient[metric,])
 numeric_grad <- vapply(seq_along(M),function(j){
   h <- 1e-5 * max(1,abs(M[j]))
   plus <- minus <- M
   plus[j] <- plus[j]+h
   minus[j] <- minus[j]-h
   (moment_indices_and_gradients(plus)[[type]]$values[[metric]]-
      moment_indices_and_gradients(minus)[[type]]$values[[metric]])/(2*h)
 },numeric(1))
 stopifnot(max(abs(analytic-numeric_grad))<2e-5)
}
# Teste importante: rendas 0 < y < 1 devem entrar nos logaritmos sem pmax(y,1).
y_small <- c(0.2,0.5,1.3,2.0,4.1,7.0)
M_small <- unlist(lapply(1:2,function(j){
  i <- which(g==j)
  c(sum(w[i]),sum(w[i]*y_small[i]),
    sum(w[i]*y_small[i]*log(y_small[i])),sum(w[i]*log(y_small[i])))
}))
rsmall <- moment_indices_and_gradients(M_small)
ms <- weighted.mean(y_small,w)
stopifnot(abs(rsmall$T$values[["total"]] - sum(w*(y_small/ms)*log(y_small/ms))/sum(w)) < tol)
stopifnot(abs(rsmall$L$values[["total"]] - sum(w*log(ms/y_small))/sum(w)) < tol)
# Invariancia de escala (para T e L): renda x 100 nao altera desigualdade.
M_scale <- unlist(lapply(1:2,function(j){
 i <- which(g==j);yy <- y[i]*100
 c(sum(w[i]),sum(w[i]*yy),sum(w[i]*yy*log(yy)),sum(w[i]*log(yy)))
}))
rs <- moment_indices_and_gradients(M_scale)
stopifnot(abs(rs$T$values[["total"]]-res$T$values[["total"]])<tol)
stopifnot(abs(rs$L$values[["total"]]-res$L$values[["total"]])<tol)

# Teste integrado: 2 estratos x 2 UPAs x 2 individuos; sem PSU solitaria.
# Importante: o texto de metodo_EP inclui '; lonely_psu=<opcao>'.
# Esse sufixo foi acrescentado ao estimador para rastreabilidade e nao
# significa uma mudanca das formulas. Nao usar uma igualdade com o texto antigo.
require_packages("survey")
test_survey_miniature <- function(method) {
  d <- data.frame(Estrato=rep(1:2,each=4),UPA=rep(rep(1:2,each=2),2),
    peso=c(2,4,3,2,5,7,1,2), renda=c(100,200,400,500,300,1000,2000,650),
    raca=c("Branca","Preta","Branca","Preta","Branca","Preta","Branca","Preta"))
  mini_cfg <- list(psu="UPA", stratification="Estrato", weight="peso",
                   lonely_psu=method)

  # O teste nao deve deixar a opcao de survey alterada para a execucao real.
  old_options <- options(survey.lonely.psu = method)
  on.exit(options(old_options), add=TRUE)

  plan <- make_design(d, mini_cfg)
  mini <- taylor_decomposition(plan, d$renda, d$raca, rep(TRUE,nrow(d)),
    year=2025, rent="TESTE", profile="figuras", cfg=mini_cfg)
  stopifnot(!is.null(mini), nrow(mini$summary) > 0L)

  # Verifica que a inferencia e por Taylor e que a opcao de UPA unica
  # registrada no resultado coincide com a escolhida neste teste.
  label <- mini$summary$metodo_EP
  expected_prefix <- "Taylor: gradiente analitico de totais HT; survey/UPA/Estrato"
  expected_suffix <- paste0("; lonely_psu=", method)
  stopifnot(all(!is.na(label)))
  stopifnot(all(startsWith(label, expected_prefix)))
  stopifnot(all(endsWith(label, expected_suffix)))

  # Estratos com duas UPAs: variancias de total identificaveis.
  stopifnot(all(is.finite(mini$summary$valor[
    mini$summary$indicador %in% c("total","dentro","entre")])))
  stopifnot(all(is.finite(mini$summary$EP[
    mini$summary$indicador == "total"])))
  # Coerencia ponto x EP x IC95% normal (1,95996...), sem truncamento.
  ci <- mini$summary[is.finite(mini$summary$EP) & mini$summary$EP >= 0, ]
  stopifnot(max(abs(ci$IC95_inf - (ci$valor - 1.95996398454005 * ci$EP))) < 1e-12,
            max(abs(ci$IC95_sup - (ci$valor + 1.95996398454005 * ci$EP))) < 1e-12)
  invisible(TRUE)
}
stopifnot(config$lonely_psu %in% c("fail", "adjust", "average"))
test_survey_miniature(config$lonely_psu)
rm(test_survey_miniature)
log_info("Testes sinteticos aprovados: chaves deflator (incluindo erros), formulas, identidades, gradientes e survey.")
