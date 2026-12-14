#!/usr/bin/env Rscript
# PARCELAS INTRAGRUPO POR GRUPO RACIAL — series temporais com IC95% (Taylor).
# EXECUCAO ISOLADA: nao altera resultados, tabelas ou figuras oficiais.
#
# O componente `dentro` da decomposicao de Theil e aberto por grupo:
#   Theil T: parcela_g = s_g * T_g (participacao de RENDA do grupo)
#   Theil L: parcela_g = p_g * L_g (participacao POPULACIONAL do grupo)
# com soma_g parcela_g = componente dentro (identidade exata, verificada por
# testes em tests/test_parcelas_intragrupo.R). Os EPs saem do MESMO motor de
# linearizacao de Taylor do pipeline (gradientes analiticos x V dos totais HT,
# UPA/Estrato, lonely_psu igual ao config), ponto ± 1,95996 x EP sem truncar.
#
# Dominio: Brasil (agregacao temporal). Perfis: monografia e figuras, com as
# rendas de concepts() de cada perfil. Grupo base: raca3 (Brancos; Negros;
# Indigenas), identica a dos resultados oficiais.
#
# Uso:
#   Rscript parcelas_intragrupo.R            # todos os anos de config$years
#   Rscript parcelas_intragrupo.R 2025       # apenas os anos pedidos
#   Rscript parcelas_intragrupo.R figuras    # so consolidar/validar/regenerar figuras
# Reprocessar um ano reescreve somente parcelas_intragrupo_<ano>.csv; a
# consolidacao, a validacao e as figuras usam todos os arquivos anuais presentes.
#
# Grava:
#   outputs/tabelas/parcelas_intragrupo_<ano>.csv
#   outputs/tabelas/parcelas_intragrupo_todos_anos.csv
#   outputs/auditoria/validacao_parcelas_intragrupo.csv  (soma vs oficial)
#   outputs/figuras/{PDF,PNG,SVG}/f10_parcelas_intragrupo_<perfil>_{T,L}.*

args_full <- commandArgs(trailingOnly = FALSE)
farg <- grep("^--file=", args_full, value = TRUE)
repo <- if (length(farg)) dirname(normalizePath(sub("^--file=", "", farg[1L]), mustWork = TRUE)) else getwd()
source(file.path(repo, "config", "config.R"), local = FALSE)
for (f in c("00_utility.R", "01_load_data.R", "02_prepare.R", "03_theil_taylor.R",
            "04_process.R", "05_plots.R"))
  source(file.path(repo, "R", f), local = FALSE, encoding = "UTF-8")
args <- commandArgs(trailingOnly = TRUE)
figuras_only <- length(args) > 0L && any(args == "figuras")
years_req <- if (figuras_only) {
  integer()
} else if (length(args)) {
  requested <- suppressWarnings(as.integer(args))
  assert(all(!is.na(requested) & requested %in% config$years),
         "Informe anos presentes em config$years (ou 'figuras' para so regenerar).")
  unique(requested)
} else config$years
require_packages(c("data.table", "arrow", "survey", "ggplot2", "ggthemes", "patchwork"))

out <- file.path(repo, "outputs")
tab_dir <- file.path(out, "tabelas")
aud_dir <- file.path(out, "auditoria")
dir.create(tab_dir, showWarnings = FALSE, recursive = TRUE)
dir.create(aud_dir, showWarnings = FALSE, recursive = TRUE)

# Testes matematicos ANTES de tocar os microdados (cultura do repositorio).
source(file.path(repo, "tests", "test_parcelas_intragrupo.R"), local = TRUE)

# --- calculo por ano: Brasil, ambos os perfis, todas as rendas ----------------
run_year_parcels <- function(year, cfg) {
  t0 <- Sys.time()
  log_info("Ano ", year, ": parcelas intragrupo — lendo PNAD (visita A",
           unname(cfg$visits[as.character(year)]), ")...")
  def <- load_deflators(cfg)
  raw <- read_year(cfg, year)
  obj <- prepare_year(raw, def, cfg, year)
  d <- obj$data
  options(survey.lonely.psu = cfg$lonely_psu, survey.adjust.domain.lonely = FALSE)
  plan <- make_design(d, cfg)
  rows <- list()
  for (profile in c("monografia", "figuras")) {
    base <- if (profile == "figuras") d$universo_figuras else rep(TRUE, nrow(d))
    race <- d$raca3
    for (rent in concepts(profile)) {
      eligible <- if (rent %in% c("ETP", "ETT", "ETF")) d$universo_trabalho else d$universo_domicilio
      key <- paste(profile, rent, "Brasil", sep = "/")
      rs <- tryCatch(taylor_group_parcels(plan, d[[rent]], race, base & eligible,
                   year, rent, profile, "Brasil", "Brasil", cfg),
        error = function(e) {
          log_info("FALHA: ", key, " | ", conditionMessage(e)); NULL
        })
      if (!is.null(rs)) rows[[length(rows) + 1L]] <- rs
    }
  }
  assert(length(rows) > 0L, paste("Nenhuma parcela calculada para", year))
  x <- data.table::rbindlist(rows, fill = TRUE)
  write_csv(x, file.path(tab_dir, paste0("parcelas_intragrupo_", year, ".csv")))
  log_info("Ano ", year, ": ", nrow(x), " linhas (",
           length(unique(x$renda)), " rendas x ",
           length(unique(x$grupo)), " grupos) em ",
           round(as.numeric(difftime(Sys.time(), t0, units = "secs")), 1), " s.")
  invisible(x)
}

for (year in years_req) {
  run_year_parcels(year, config)
  gc(verbose = FALSE)
}

# --- consolidacao de TODOS os anos processados -------------------------------
year_files <- sort(list.files(tab_dir, pattern = "^parcelas_intragrupo_[0-9]{4}\\.csv$",
                              full.names = TRUE))
assert(length(year_files) > 0L, "Nenhum arquivo anual de parcelas para consolidar.")
cons <- data.table::rbindlist(lapply(year_files, function(f)
  data.table::fread(f, encoding = "UTF-8")), fill = TRUE)
data.table::setorder(cons, ano, perfil, renda, tipo, indicador, grupo)
write_csv(cons, file.path(tab_dir, "parcelas_intragrupo_todos_anos.csv"))
log_info("Consolidado: ", nrow(cons), " linhas, anos ",
         paste(range(cons$ano), collapse = "-"), " -> parcelas_intragrupo_todos_anos.csv")

# --- validacao: soma das parcelas == decomposicao oficial --------------------
# Os pontuais oficiais saem dos MESMOS totais HT; qualquer diferenca maior que
# a tolerancia indica divergencia de codigo ou de amostra e INTERROMPE.
val <- list()
for (yr in sort(unique(cons$ano))) {
  oficial_file <- file.path(tab_dir, paste0("decomposicoes_", yr, ".csv"))
  if (!file.exists(oficial_file)) {
    log_info("AVISO: sem decomposicoes_", yr, ".csv oficial; validacao pulada para o ano.")
    next
  }
  ofi <- data.table::fread(oficial_file, encoding = "UTF-8")
  ofi <- ofi[ofi$dominio == "Brasil" & ofi$painel == "Brasil" &
             ofi$indicador %in% c("dentro", "parcela_dentro_pct"),
             .(perfil, renda, tipo, indicador, valor_oficial = valor)]
  md <- cons[cons$ano == yr & cons$indicador == "dentro_grupo",
             .(soma_dentro = sum(valor, na.rm = TRUE)), by = .(perfil, renda, tipo)]
  mp <- cons[cons$ano == yr & cons$indicador == "parcela_grupo_pct",
             .(soma_pct = sum(valor, na.rm = TRUE)), by = .(perfil, renda, tipo)]
  v <- merge(md, mp, by = c("perfil", "renda", "tipo"), all = TRUE)
  v <- merge(v, ofi[ofi$indicador == "dentro", .(perfil, renda, tipo, dentro_oficial = valor_oficial)],
             by = c("perfil", "renda", "tipo"), all.x = TRUE)
  v <- merge(v, ofi[ofi$indicador == "parcela_dentro_pct",
                    .(perfil, renda, tipo, parcela_oficial = valor_oficial)],
             by = c("perfil", "renda", "tipo"), all.x = TRUE)
  v[, ano := yr]
  val[[length(val) + 1L]] <- v
}
val <- data.table::rbindlist(val, fill = TRUE)
val[, dif_dentro := soma_dentro - dentro_oficial]
val[, dif_pct := soma_pct - parcela_oficial]
data.table::setorder(val, ano, perfil, renda, tipo)
write_csv(val, file.path(aud_dir, "validacao_parcelas_intragrupo.csv"))
worst_d <- suppressWarnings(max(abs(val$dif_dentro), na.rm = TRUE))
worst_p <- suppressWarnings(max(abs(val$dif_pct), na.rm = TRUE))
assert(is.finite(worst_d) && worst_d < 1e-8,
       paste("Soma das parcelas divergiu do 'dentro' oficial (max |dif| =", worst_d, ")"))
assert(is.finite(worst_p) && worst_p < 1e-6,
       paste("Soma dos pct divergiu da parcela_dentro_pct oficial (max |dif| =", worst_p, ")"))
log_info("Validacao vs oficial: max |dif dentro| = ", format(worst_d, scientific = TRUE),
         "; max |dif parcela pct| = ", format(worst_p, scientific = TRUE),
         " -> auditoria/validacao_parcelas_intragrupo.csv")

# --- figuras f10: series temporais por grupo com IC95% -----------------------
# Cores da paleta do repositorio (azul/vermelho/laranja); rotulo com acento.
GROUP_LABELS <- c(Brancos = "Brancos", Negros = "Negros", Indigenas = "Ind\u00edgenas")
COLOR_GROUPS <- c("Brancos" = "#536981", "Negros" = "#B72A31", "Ind\u00edgenas" = "#D17905")
SHAPE_GROUPS <- c("Brancos" = 16, "Negros" = 17, "Ind\u00edgenas" = 15)
banda_a5 <- data.frame(xmin = 2019.5, xmax = 2021.5, ymin = -Inf, ymax = Inf)

parcelas_panel <- function(d, ylab, xlab) {
  # IC95% por BARRAS DE ERRO verticais (padrao do repositorio; sem geom_ribbon).
  # Barras na cor da serie, desenhadas antes das linhas/pontos.
  ggplot2::ggplot(d, ggplot2::aes(ano, valor, colour = grupo_rotulo,
                                  shape = grupo_rotulo)) +
    ggplot2::geom_rect(data = banda_a5,
                       ggplot2::aes(xmin = xmin, xmax = xmax, ymin = ymin, ymax = ymax),
                       inherit.aes = FALSE, fill = "grey85", alpha = .25) +
    ggplot2::geom_errorbar(ggplot2::aes(ymin = IC95_inf, ymax = IC95_sup),
                           width = .25, linewidth = .55, na.rm = TRUE) +
    ggplot2::geom_line(linewidth = .75, na.rm = TRUE) +
    ggplot2::geom_point(size = 1.6, na.rm = TRUE) +
    ggplot2::facet_wrap(~renda, nrow = 1) +
    ggplot2::scale_colour_manual(values = COLOR_GROUPS) +
    ggplot2::scale_shape_manual(values = SHAPE_GROUPS) +
    ggplot2::labs(x = xlab, y = ylab, colour = NULL, shape = NULL) + base_stata()
}

make_f10_parcels <- function(tab, cfg, outbox) {
  wrap_cap <- function(s, w = 110L) paste(strwrap(s, width = w), collapse = "\n")
  # NOMEAR as variaveis de loop SEM COLISAO com colunas de tab: dentro de
  # tab[..., ] o data.table resolve nomes ambiguos como COLUNA primeiro
  # (mesma classe de bug corrigida em R/06_diagnostics.R em 19/11/2026).
  for (prof in c("figuras", "monografia")) {
    rents <- concepts(prof)
    for (ind_tipo in c("T", "L")) {
      d0 <- data.table::copy(tab[tab$perfil == prof & tab$tipo == ind_tipo, ])
      d0 <- d0[d0$renda %in% rents, ]
      if (!nrow(d0) || length(unique(d0$ano)) < 2L) next
      # Figuras do perfil figuras sem a serie dos Indigenas: as parcelas do grupo
      # ficam proximas de zero e distorceriam a escala das demais series
      # (pedido do autor, 22/11/2026). Os valores permanecem integralmente nos
      # CSVs e a exclusao e registrada em nota na propria figura.
      excluir_ind <- prof == "figuras"
      if (excluir_ind) d0 <- d0[d0$grupo != "Indigenas", ]
      d0[, grupo_rotulo := factor(GROUP_LABELS[match(grupo, names(GROUP_LABELS))],
                                  levels = unname(GROUP_LABELS))]
      d0[, renda := factor(renda, levels = rents)]
      top <- parcelas_panel(d0[d0$indicador == "dentro_grupo", ],
                            "Contribuição intragrupo (pontos do índice)", NULL)
      bottom <- parcelas_panel(d0[d0$indicador == "parcela_grupo_pct", ],
                               "Parcela do índice total (%)", "Ano")
      sem_ic <- d0[!is.finite(d0$IC95_inf) | !is.finite(d0$IC95_sup), .N]
      anoslab <- paste(range(d0$ano), collapse = "\u2013")
      peso <- if (ind_tipo == "T")
        "Theil T pondera cada grupo pela participação de renda (parcela s_g·T_g)" else
        "Theil L pondera cada grupo pela participação populacional (parcela p_g·L_g)"
      universo <- if (prof == "figuras")
        "perfil figuras: 25\u201364 anos na força de trabalho" else
        "perfil monografia: rendas de trabalho 14+ e domiciliares dos moradores elegíveis"
      caption <- paste(if (sem_ic > 0L) paste0(
        "ATENÇÃO: ", sem_ic, " ponto(s) sem IC95%; consultar status_EP/avisos ",
        "em parcelas_intragrupo_todos_anos.csv. ") else "",
        "Faixa cinza: anos de visita A5 (2020 e 2021). IC95% = ponto ± 1,95996 × EP ",
        "por linearização de Taylor, sem truncamento; não são testes de tendência. ",
        "A soma das parcelas dos grupos reproduz o componente dentro. ",
        if (excluir_ind) paste0(
          "Nota: a série dos Indígenas foi excluída do gráfico por apresentar ",
          "valores próximos de zero, que distorceriam a escala das demais séries; ",
          "seus valores permanecem em parcelas_intragrupo_todos_anos.csv. ") else "",
        "Fonte: PNAD Contínua \u2013 IBGE.")
      p <- (top / bottom) +
        patchwork::plot_layout(heights = c(1, 1), guides = "collect") +
        patchwork::plot_annotation(
          title = paste0("Parcelas intragrupo por grupo racial — Theil ", ind_tipo, ", ", anoslab),
          subtitle = paste(universo, "\u2022", peso,
                           "\u2022 topo: pontos do índice; base: % do índice total"),
          caption = wrap_cap(caption),
          theme = ggplot2::theme(plot.title = ggplot2::element_text(face = "bold", size = 14),
                                 plot.caption = ggplot2::element_text(size = 8, hjust = 0))) &
        ggplot2::theme(legend.position = "bottom")
      save_figure(p, paste0("f10_parcelas_intragrupo_", prof, "_", ind_tipo), cfg, outbox,
                  width = 12, height = 9)
      log_info("Figura f10_parcelas_intragrupo_", prof, "_", ind_tipo, " gravada (",
               sem_ic, " pontos sem IC95%",
               if (excluir_ind) "; série dos Indígenas excluída da figura" else "", ").")
    }
  }
}

if (length(unique(cons$ano)) >= 2L) {
  make_f10_parcels(cons, config, out)
} else {
  log_info("Apenas um ano presente: figuras temporais exigem dois ou mais anos ",
           "(reexecute os demais anos).")
}

# Resumo no log: 2025 (ou ultimo ano disponivel), ETT/HTRPC, Theil T.
# Mesma precaucao de escopo: variavel prof_show nao colide com coluna perfil.
yr_show <- max(cons$ano)
for (prof_show in c("figuras", "monografia")) {
  rent_show <- if (prof_show == "figuras") "ETT" else "HTRPC"
  s <- cons[cons$ano == yr_show & cons$perfil == prof_show & cons$renda == rent_show &
            cons$tipo == "T", .(grupo, indicador, valor = round(valor, 4),
                                EP = round(EP, 4))]
  if (nrow(s)) {
    log_info("Parcelas ", prof_show, " / ", rent_show, " / Theil T — ", yr_show, ":")
    print(s)
  }
}
log_info("Parcelas intragrupo concluidas. Tabelas em ", normalizePath(tab_dir, winslash = "/"),
         "; figuras em outputs/figuras/.")
