# Teste de integridade dos OUTPUTS oficiais (independente de microdados).
# Confere: identidades aditivas do Theil, coerencia EP x IC95%, cobertura de
# anos, rotulos ocupacionais finais, presenca dos PDFs/PNGs e consistencia do
# consolidado com os CSVs anuais. Tolerancias numericas explicitas.
# Uso: Rscript tests/test_outputs_integridade.R  (ou source() na raiz do repo)
args <- commandArgs(trailingOnly = FALSE)
sf <- grep("^--file=", args, value = TRUE)
repo <- if (length(sf)) {
  dirname(dirname(normalizePath(sub("^--file=", "", sf[1L]), mustWork = TRUE)))
} else if (file.exists("R/00_utility.R")) {
  getwd()
} else if (file.exists("../R/00_utility.R")) {
  normalizePath("..", mustWork = TRUE)
} else {
  stop("Execute a partir da raiz do repositorio.")
}
stopifnot(requireNamespace("data.table", quietly = TRUE))

# Pasta de outputs: nova execucao (outputs/) ou, em sua ausencia, o snapshot
# congelado da monografia (resultados/), com estrutura identica.
outdir <- file.path(repo, "outputs")
if (!file.exists(file.path(outdir, "tabelas", "decomposicoes_todos_anos.csv")) &&
    file.exists(file.path(repo, "resultados", "tabelas", "decomposicoes_todos_anos.csv"))) {
  outdir <- file.path(repo, "resultados")
  message("Usando o snapshot congelado em resultados/.")
}
tab <- file.path(outdir, "tabelas")
allcsv <- file.path(tab, "decomposicoes_todos_anos.csv")
if (!file.exists(allcsv)) {
  message("SKIP: outputs/tabelas/decomposicoes_todos_anos.csv inexistente; rode Rscript run.R.")
} else {
  d <- data.table::fread(allcsv, encoding = "UTF-8", na.strings = c("NA", ""))

  # 1) Identidade aditiva de Theil e definicao das parcelas (tol. explicitas).
  z <- data.table::dcast(d[tipo == "T"],
      ano + perfil + renda + dominio + painel ~ indicador, value.var = "valor")
  stopifnot(max(abs(z$total - z$dentro - z$entre), na.rm = TRUE) < 1e-7)
  stopifnot(max(abs(z$parcela_dentro_pct - 100 * z$dentro / z$total), na.rm = TRUE) < 1e-6)
  p <- d$valor[d$indicador == "parcela_dentro_pct"]
  p <- p[is.finite(p)]
  stopifnot(all(p > 0 & p <= 100 + 1e-12))

  # 2) Coerencia EP x IC95% normal (1,95996...), sem truncamento em [0,100].
  ok <- is.finite(d$EP) & d$EP >= 0 & is.finite(d$IC95_inf) & is.finite(d$IC95_sup)
  crit <- 1.95996398454005
  stopifnot(max(abs(d$IC95_inf[ok] - (d$valor[ok] - crit * d$EP[ok]))) < 1e-9)
  stopifnot(max(abs(d$IC95_sup[ok] - (d$valor[ok] + crit * d$EP[ok]))) < 1e-9)

  # 3) Anos processados coincidem com config$years (2012-2025).
  source(file.path(repo, "config", "config.R"), local = FALSE)
  stopifnot(setequal(as.integer(unique(d$ano)), as.integer(config$years)))

  # 4) Consolidado = uniao exata dos CSVs anuais (chaves e valores).
  yr <- data.table::rbindlist(lapply(sort(config$years), function(y) {
    f <- file.path(tab, paste0("decomposicoes_", y, ".csv"))
    stopifnot(file.exists(f))
    data.table::fread(f, encoding = "UTF-8", na.strings = c("NA", ""))
  }))
  keys <- c("ano", "perfil", "renda", "dominio", "painel", "tipo", "indicador")
  stopifnot(nrow(yr) == nrow(d))
  a <- d[, c(keys, "valor"), with = FALSE]
  b <- yr[, c(keys, "valor"), with = FALSE]
  data.table::setorderv(a, keys)
  data.table::setorderv(b, keys)
  stopifnot(identical(is.na(a$valor), is.na(b$valor)))
  stopifnot(max(abs(a$valor - b$valor), na.rm = TRUE) < 1e-9)

  # 5) Rotulos ocupacionais finais: tres categorias; nomenclatura antiga ausente.
  esp <- c("Agropecu\u00e1ria, of\u00edcios e ocupa\u00e7\u00f5es elementares",
           "Administra\u00e7\u00e3o, servi\u00e7os e opera\u00e7\u00e3o",
           "Dire\u00e7\u00e3o, profiss\u00f5es e t\u00e9cnicos")
  occ <- unique(d[dominio == "ocupacao"]$painel)
  stopifnot(setequal(occ, esp))
  pos <- unique(d[dominio == "posicao"]$painel)
  stopifnot(setequal(pos, c("Assalariados", "Aut\u00f4nomos e empregadores")))
  bad <- d$painel[!is.na(d$painel)]
  stopifnot(!any(grepl("Qualifica", bad, fixed = TRUE) |
                  grepl("(Alta)", bad, fixed = TRUE) |
                  grepl("(m\u00e9dia)", bad, fixed = TRUE) |
                  grepl("(baixa)", bad, fixed = TRUE) |
                  grepl("Autonomos", bad, fixed = TRUE)))

  # 6) Figuras: PDF vetorial + PNG de alta resolucao das 11 familias.
  # f04b_grupamentos_ocupacionais e o nome principal; f04b_qualificacao e
  # mantido como alias de compatibilidade.
  figs <- c("f01_conceitos", "f02_trajetorias", "f03_cinco_series",
            "f04a_escolaridade", "f04b_grupamentos_ocupacionais",
            "f04b_qualificacao", "f05a_sexo",
            "f05b_faixa_etaria", "f06a_posicao", "f06b_area",
            "f08_uf_incerteza", "f09_theil_l")
  for (f in figs) {
    stopifnot(file.exists(file.path(outdir, "figuras", "PDF", paste0(f, ".pdf"))),
              file.exists(file.path(outdir, "figuras", "PNG", paste0(f, ".png"))))
  }
  if (isTRUE(config$make_maps)) {
    for (f in c("f07_mapa_2012", "f07_mapa_2025", "f07_mapas_2012_2025")) {
      stopifnot(file.exists(file.path(outdir, "mapas", "PDF", paste0(f, ".pdf"))),
                file.exists(file.path(outdir, "mapas", "PNG", paste0(f, ".png"))))
    }
  }
  if (identical(outdir, file.path(repo, "resultados"))) {
    message("OK: integridade do SNAPSHOT em resultados/ confirmada (identidades, EP/IC, anos, figuras e rotulos).")
  } else {
    message("OK: integridade dos outputs confirmada (identidades, EP/IC, anos, figuras e rotulos).")
  }
}
