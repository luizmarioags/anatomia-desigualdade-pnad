# ETAPA 5: onze familias de figuras, padrao visual do capitulo.
# Preferencia por ggthemes::theme_stata, cores cinza/vermelho/azul.
# Figuras SEM estimativa ou IC valido mantem ausencia; nunca inventam barras.

LABELS_INCOME <- c(ETP="ETP", ETT="ETT", ETF="ETF", ETRPC="ETRPC", EDTPC="EDTPC")
COLOR_COMP <- c(entre="#A0A0A0", dentro="#B72A31", total="#4E6580")
# Rotulos capitalizados das componentes: vetores NOMEADOS para casar com os
# levels minusculos dos fatores sem depender da ordem dos breaks.
COMP_LABELS <- c(dentro="Dentro", entre="Entre", total="Total")
FONT_BASE <- 11
# Rotulos percentuais em pt-BR: duas casas decimais com virgula.
fmt_pct <- function(x) paste0(sub("\\.", ",", sprintf("%.2f", x)), "%")
base_stata <- function() {
  ggthemes::theme_stata(base_size=FONT_BASE) +
    ggplot2::theme(plot.title=ggplot2::element_text(face="bold",size=14),
      plot.subtitle=ggplot2::element_text(size=10),
      legend.position="bottom", panel.grid.minor=ggplot2::element_blank(),
      plot.margin=ggplot2::margin(8,8,10,8))
}

save_figure <- function(p, fname, cfg, out, width=11, height=6.2, is_map=FALSE) {
  target <- if (is_map) "mapas" else "figuras"
  for (format in cfg$formats) {
    ext <- switch(format, PDF="pdf", PNG="png", SVG="svg", stop("Formato desconhecido: ",format))
    path <- file.path(out,target,format,paste0(fname,".",ext))
    dir.create(dirname(path),recursive=TRUE,showWarnings=FALSE)
    ggplot2::ggsave(path,plot=p,width=width,height=height,units="in",dpi=cfg$dpi,
                    bg="white",limitsize=FALSE)
  }
}

get_tidy <- function(all) {
  dt <- data.table::as.data.table(all)
  dt[perfil=="figuras" & renda %in% names(LABELS_INCOME)]
}

index_panel <- function(dat, horizontal=TRUE) {
  d <- data.table::copy(dat[indicador %in% c("entre","dentro","total")])
  d[, componente := factor(indicador,levels=c("entre","dentro","total"),
                           labels=c("Entre","Dentro","Total"))]
  if (horizontal) {
    ggplot2::ggplot(d,ggplot2::aes(x=painel,y=valor,fill=indicador)) +
      ggplot2::geom_col(position=ggplot2::position_dodge(width=.72),width=.65,colour="#292929",linewidth=.25) +
      ggplot2::coord_flip() +
      ggplot2::scale_fill_manual(values=COLOR_COMP,breaks=c("entre","dentro","total"),
                                 labels=c("Entre","Dentro","Total")) +
      ggplot2::labs(x=NULL,y="Índice de Theil T",fill=NULL) + base_stata()
  } else {
    ggplot2::ggplot(d,ggplot2::aes(x=painel,y=valor,fill=indicador)) +
      ggplot2::geom_col(position=ggplot2::position_dodge(width=.72),width=.65) +
      ggplot2::scale_fill_manual(values=COLOR_COMP) +
      ggplot2::labs(x=NULL,y="Índice de Theil T",fill=NULL) + base_stata()
  }
}

share_panel <- function(dat) {
  d <- dat[indicador == "parcela_dentro_pct"]
  ggplot2::ggplot(d,ggplot2::aes(x=valor,y=painel)) +
    ggplot2::geom_errorbar(ggplot2::aes(xmin=IC95_inf,xmax=IC95_sup),
                    orientation="y",width=.14,colour="#B72A31",na.rm=TRUE) +
    ggplot2::geom_point(colour="#B72A31",size=2.2) +
    ggplot2::geom_text(ggplot2::aes(label=fmt_pct(valor)),
                vjust=-.9,size=3,colour="#525252") +
    ggplot2::labs(x="Parcela dentro dos grupos (%)",y=NULL) + base_stata() +
    # Os nomes dos dominios ja aparecem na coluna de barras a esquerda.
    # Repeti-los aqui causava sobreposicao em f05/f06.
    ggplot2::theme(axis.text.y=ggplot2::element_blank(),
                   axis.ticks.y=ggplot2::element_blank())
}

plot_paired <- function(dat, title, subtitle) {
  # Linhas/ICs fora da tela nunca sao truncados no CSV; enquadramento automatico.
  a <- index_panel(dat); b <- share_panel(dat)
  missing <- dat[indicador=="parcela_dentro_pct" &
                   !(is.finite(IC95_inf) & is.finite(IC95_sup)), .N]
  warning_ci <- if (missing) paste0(
    "ATENÇÃO: ", missing, " ponto(s) sem IC95%. Consultar outputs/auditoria/diagnostico_ep_ausente.csv")
    else "Intervalos de confiança de 95% por linearização de Taylor."
  (a + b + patchwork::plot_layout(widths=c(1.15,1))) +
    patchwork::plot_annotation(title=title, subtitle=subtitle, caption=warning_ci,
        theme=ggplot2::theme(plot.title=ggplot2::element_text(face="bold",size=14),
                              plot.caption=ggplot2::element_text(size=8,hjust=0)))
}

plot_grouped_subplots <- function(dat, title, subtitle, reference=NA_real_, nota=NULL) {
  # Subplots por categoria: nomes longos viram titulos de faceta quebrados em
  # DUAS linhas (largura 24), nao rotulos de eixo; linha pontilhada = Brasil.
  wrap_lab <- function(lab) paste(strwrap(lab, width=24L), collapse="\n")
  d <- data.table::copy(dat)
  lv <- if (is.factor(d$painel)) levels(d$painel) else unique(as.character(d$painel))
  d[, rotulo := factor(vapply(as.character(painel), wrap_lab, character(1)),
                       levels=vapply(lv, wrap_lab, character(1)))]
  ind <- d[indicador %in% c("entre","dentro","total")]
  ind[, componente := factor(indicador, levels=c("entre","dentro","total"),
                             labels=c("Entre","Dentro","Total"))]
  top <- ggplot2::ggplot(ind,ggplot2::aes(componente,valor,fill=indicador)) +
    ggplot2::geom_col(width=.65,colour="#292929",linewidth=.25) +
    ggplot2::facet_wrap(~rotulo,nrow=1) +
    ggplot2::scale_fill_manual(values=COLOR_COMP,guide="none") +
    ggplot2::labs(x=NULL,y="Índice de Theil T") + base_stata()
  sha <- d[indicador == "parcela_dentro_pct"]
  bottom <- ggplot2::ggplot(sha,ggplot2::aes(x=1,y=valor)) +
    {if (is.finite(reference)) ggplot2::geom_hline(yintercept=reference,
                                                   linetype="dotted",colour="#555555")} +
    ggplot2::geom_errorbar(ggplot2::aes(ymin=IC95_inf,ymax=IC95_sup),
                           width=.2,colour="#B72A31",na.rm=TRUE) +
    ggplot2::geom_point(colour="#B72A31",size=2.4,na.rm=TRUE) +
    ggplot2::geom_text(ggplot2::aes(label=fmt_pct(valor)),
                        vjust=-1.1,size=3,colour="#525252",na.rm=TRUE) +
    ggplot2::facet_wrap(~rotulo,nrow=1) +
    ggplot2::labs(x=NULL,y="Parcela dentro dos grupos (%)") + base_stata() +
    ggplot2::theme(strip.text=ggplot2::element_blank(),
                   strip.background=ggplot2::element_blank(),
                   axis.text.x=ggplot2::element_blank(),
                   axis.ticks.x=ggplot2::element_blank())
  missing <- sha[!(is.finite(IC95_inf) & is.finite(IC95_sup)), .N]
  warning_ci <- if (missing) paste0(
    "ATENÇÃO: ", missing, " ponto(s) sem IC95%. Consultar outputs/auditoria/diagnostico_ep_ausente.csv")
    else "Intervalos de confiança de 95% por linearização de Taylor."
  if (!is.null(nota)) warning_ci <- paste(nota, warning_ci)
  (top / bottom) + patchwork::plot_layout(heights=c(1.3,1)) +
    patchwork::plot_annotation(title=title, subtitle=subtitle, caption=warning_ci,
        theme=ggplot2::theme(plot.title=ggplot2::element_text(face="bold",size=14),
                              plot.caption=ggplot2::element_text(size=8,hjust=0)))
}

make_f01 <- function(dt,cfg,out) {
  d <- data.table::copy(dt[ano==2025 & dominio=="Brasil" & tipo=="T"])
  d[, painel := factor(renda,levels=rev(names(LABELS_INCOME)))]
  save_figure(plot_paired(d,"Desigualdade e participação intragrupo — 2025",
   "Cinco conceitos de renda • Decomposição por grupos raciais; 25–64 anos na força de trabalho."),
   "f01_conceitos",cfg,out)
}

make_f02 <- function(dt,cfg,out) {
  d <- dt[dominio=="Brasil" & renda %in% c("ETT","EDTPC") & tipo=="T"]
  z <- d[indicador %in% c("total","dentro","entre")]
  z[, indicador := factor(indicador,levels=c("dentro","entre","total"))]
  # A faixa cinza identifica somente os anos com quinta visita (2020 e 2021).
  # A1 retorna em 2022; as linhas anuais sao descritivas.
  p1 <- ggplot2::ggplot(z,ggplot2::aes(ano,valor,colour=indicador,linetype=indicador)) +
    ggplot2::geom_rect(data=data.frame(xmin=2019.5,xmax=2021.5,ymin=-Inf,ymax=Inf),
                 ggplot2::aes(xmin=xmin,xmax=xmax,ymin=ymin,ymax=ymax),
                 inherit.aes=FALSE,fill="grey85",alpha=.25) +
    ggplot2::geom_line(linewidth=.85) +
    ggplot2::facet_wrap(~renda,nrow=1) +
    ggplot2::scale_colour_manual(values=COLOR_COMP,labels=COMP_LABELS) +
    ggplot2::scale_linetype(labels=COMP_LABELS) +
    ggplot2::labs(x=NULL,y="Theil T",colour=NULL,linetype=NULL) + base_stata()
  s <- d[indicador=="parcela_dentro_pct"]
  p2 <- ggplot2::ggplot(s,ggplot2::aes(ano,valor)) +
    ggplot2::geom_rect(data=data.frame(xmin=2019.5,xmax=2021.5,ymin=-Inf,ymax=Inf),
                 ggplot2::aes(xmin=xmin,xmax=xmax,ymin=ymin,ymax=ymax),
                 inherit.aes=FALSE,fill="grey85",alpha=.25) +
    ggplot2::geom_errorbar(ggplot2::aes(ymin=IC95_inf,ymax=IC95_sup),
                           width=.25,linewidth=.55,colour="#B72A31",na.rm=TRUE) +
    ggplot2::geom_line(colour="#B72A31",linewidth=.8) +
    ggplot2::geom_point(colour="#B72A31",size=1.2) +
    ggplot2::facet_wrap(~renda,nrow=1) +
    ggplot2::labs(x="Ano",y="Parcela dentro (%)",
      caption="Barras de erro: IC95% pontuais de linearização de Taylor — não são testes de tendência.") + base_stata()
  p <- (p1 / p2) + patchwork::plot_layout(heights=c(1,1)) +
    patchwork::plot_annotation(title="Trajetórias do Theil T e da parcela interna — 2012–2025",
      subtitle="ETT e EDTPC • A5 em 2020–2021; A1 em 2022 e nos demais anos; IC95% por Taylor.")
  save_figure(p,"f02_trajetorias",cfg,out,height=9)
}

make_f03 <- function(dt,cfg,out) {
  d <- dt[dominio=="Brasil" & tipo=="T" & indicador=="parcela_dentro_pct"]
  # Cinco series com cores proximas ganham tambem tipo de linha e simbolo,
  # preservando os valores sem suavizacao.
  p <- ggplot2::ggplot(d,ggplot2::aes(ano,valor,colour=renda,linetype=renda,shape=renda)) +
       ggplot2::geom_line(linewidth=.8) + ggplot2::geom_point(size=1.7) +
       ggplot2::scale_colour_manual(values=c(ETP="#B72A31",ETT="#A40000",ETF="#536981",
                                       ETRPC="#315177",EDTPC="#979797")) +
       ggplot2::scale_linetype_manual(values=c(ETP="solid",ETT="longdash",ETF="dotdash",
                                        ETRPC="dashed",EDTPC="twodash")) +
       ggplot2::scale_shape_manual(values=c(ETP=16,ETT=17,ETF=15,ETRPC=18,EDTPC=1)) +
       ggplot2::scale_x_continuous(breaks=2012:2025) +
       ggplot2::labs(title="Participação intragrupo por conceito de renda — Brasil, 2012–2025",
          subtitle="Cinco conceitos de renda • Evolução descritiva, amostra de 25–64 anos na força de trabalho.",
          caption="Nota: eixo percentual ampliado para destacar diferenças; estimativas sem suavização.",
          x=NULL,y="Parcela dentro dos grupos (%)",colour=NULL,linetype=NULL,shape=NULL) + base_stata()
  save_figure(p,"f03_cinco_series",cfg,out,width=12)
}

make_domains <- function(dt,cfg,out) {
  # Um grafico (arquivo) por recorte: cada figura traz apenas as categorias do
  # proprio recorte, evitando listas longas e poluidas em um unico painel.
  plans <- list(
   list(kind="superior",name="f04a_escolaridade",
     title="Escolaridade — ETT, 2025",
     ordered=c("Sem superior completo","Superior completo")),
    list(kind="ocupacao",name="f04b_grupamentos_ocupacionais",
      alias="f04b_qualificacao",
      title="Grupamentos ocupacionais — ETT, 2025",
      layout="subplots",
      subtitle="Decomposição racial dentro de cada grupamento ocupacional (VD4011).",
      nota="Nota: três agrupamentos analíticos dos grupamentos oficiais do IBGE.",
      ordered=c("Agropecuária, ofícios e ocupações elementares",
                "Administração, serviços e operação",
                "Direção, profissões e técnicos")),
   list(kind="sexo",name="f05a_sexo",
     title="Sexo — ETT, 2025",
     ordered=c("Homens","Mulheres")),
   list(kind="faixa_etaria",name="f05b_faixa_etaria",
      title="Faixas etárias — ETT, 2025",
     ordered=c("25-34 anos","35-44 anos","45-54 anos","55-64 anos")),
   list(kind="posicao",name="f06a_posicao",
      title="Posição no trabalho — ETT, 2025",
      ordered=c("Assalariados","Autônomos e empregadores")),
   list(kind="area",name="f06b_area",
      title="Área de residência — ETT, 2025",
     ordered=c("Rural","Urbana")))
  br <- dt[ano==2025 & dominio=="Brasil" & renda=="ETT" & tipo=="T" &
           indicador=="parcela_dentro_pct", valor][1L]
  for (s in plans) {
    x <- data.table::copy(dt[ano==2025 & renda=="ETT" & tipo=="T" & dominio == s$kind])
    if (!nrow(x)) next
    observed <- unique(as.character(x$painel))
    missing <- setdiff(s$ordered,observed)
    if (length(missing)) log_info("ATENCAO - ",s$name,
        ": dominios ausentes dos resultados: ",paste(missing,collapse=", "))
    x[, painel := factor(painel,levels=rev(c(intersect(s$ordered,observed),
                                             setdiff(observed,s$ordered))))]
    subtitle <- if (!is.null(s$subtitle)) s$subtitle else paste(
      "Decomposição racial em cada categoria do recorte; 25–64 anos na força",
      "de trabalho. Não é decomposição ENTRE categorias.")
    p <- if (identical(s$layout,"subplots"))
      plot_grouped_subplots(x,s$title,subtitle,reference=br,nota=s$nota)
    else plot_paired(x,s$title,subtitle)
    h <- if (identical(s$layout,"subplots")) 7 else 6.2
    save_figure(p,s$name,cfg,out,height=h)
    if (!is.null(s$alias)) save_figure(p,s$alias,cfg,out,height=h)
  }
}

make_f08 <- function(dt,cfg,out) {
  d <- data.table::copy(dt[ano==2025 & dominio=="UF" & renda=="ETT" & tipo=="T" &
                           indicador=="parcela_dentro_pct"])
  if (!nrow(d)) return(invisible(NULL))
  d[, painel := factor(painel,levels=painel[order(valor)])]
  br <- dt[ano==2025 & dominio=="Brasil" & renda=="ETT" & tipo=="T" &
           indicador=="parcela_dentro_pct",valor][1L]
  p <- ggplot2::ggplot(d,ggplot2::aes(valor,painel)) +
    ggplot2::geom_vline(xintercept=br,linetype="dotted",colour="#555555") +
    ggplot2::geom_errorbar(ggplot2::aes(xmin=IC95_inf,xmax=IC95_sup),
                           orientation="y",width=0,colour="#B72A31",na.rm=TRUE) +
    ggplot2::geom_point(colour="#B72A31",size=1.9) +
    ggplot2::labs(title="Participação intragrupo por unidade da Federação — ETT, 2025",
      subtitle="Decomposição racial em cada UF • IC95% Taylor não truncados.",
      caption=if (any(!is.finite(d$IC95_inf) | !is.finite(d$IC95_sup)))
        "ATENÇÃO: pontos sem barra possuem IC95% indisponível; consultar auditoria." else
        "Fonte: PNAD Contínua – IBGE. IC95%: linearização de Taylor. Ordenação descritiva; diferenças não testadas.",
      x="Parcela dentro dos grupos (%)",y=NULL) + base_stata()
  # Rotulo explicito do valor nacional junto a linha de referencia (exigido na
  # revisao final); posicionado acima do primeiro painel (maior estimativa).
  topo <- utils::tail(levels(d$painel),1L)
  p <- p + ggplot2::annotate("text",x=br,y=topo,vjust=-1.15,hjust=-0.08,size=3.1,
      colour="#333333",label=paste0("Brasil: ",fmt_pct(br)))
  save_figure(p,"f08_uf_incerteza",cfg,out,height=10.5,width=8)
}

make_f09 <- function(dt,cfg,out) {
  d <- dt[ano==2025 & dominio=="Brasil" & indicador=="parcela_dentro_pct"]
  d[, renda := factor(renda,levels=rev(names(LABELS_INCOME)))]
  p <- ggplot2::ggplot(d,ggplot2::aes(valor,renda,colour=tipo)) +
    ggplot2::geom_errorbar(ggplot2::aes(xmin=IC95_inf,xmax=IC95_sup),
                           orientation="y",width=.12,
                           position=ggplot2::position_dodge(width=.38),na.rm=TRUE) +
    ggplot2::geom_point(position=ggplot2::position_dodge(width=.38),size=2) +
    ggplot2::scale_colour_manual(values=c(T="#B72A31",L="#536981"),
      labels=c(T="Theil T",L="Theil L")) +
    ggplot2::labs(title="Participação intragrupo: comparação Theil T × Theil L — 2025",
      subtitle="Cinco conceitos de renda • Amostras positivas; sem somar constantes ao logaritmo.",
      caption=if (any(!is.finite(d$IC95_inf) | !is.finite(d$IC95_sup)))
        "ATENÇÃO: IC95% indisponível para parte dos pontos; consultar auditoria." else
        "Fonte: PNAD Contínua – IBGE. IC95%: linearização de Taylor. T e L usam a mesma amostra positiva de cada conceito; sensibilidades distributivas distintas.",
      x="Parcela dentro (%)",y=NULL,colour=NULL) + base_stata()
  save_figure(p,"f09_theil_l",cfg,out)
}

load_state_shapes <- function(cfg) {
  if (nzchar(cfg$map_local)) {
    assert(file.exists(cfg$map_local),paste("Malha local ausente:",cfg$map_local))
    if (grepl("\\.rds$",cfg$map_local,ignore.case=TRUE)) return(readRDS(cfg$map_local))
    return(sf::st_read(cfg$map_local,quiet=TRUE))
  }
  if (!requireNamespace("geobr",quietly=TRUE)) {
    log_info("MAPA PENDENTE: instale geobr ou configure map_local. Nenhum mapa sera inventado.")
    return(NULL)
  }
  tryCatch(geobr::read_state(code_state="all",year=cfg$map_year,showProgress=FALSE),
           error=function(e) {log_info("Malha indisponivel: ",conditionMessage(e));NULL})
}

make_maps <- function(dt,cfg,out) {
  if (!isTRUE(cfg$make_maps)) return(invisible(NULL))
  shape <- load_state_shapes(cfg)
  if (is.null(shape)) return(invisible(NULL))
  require_packages("sf")
  code_column <- intersect(c("code_state","UF","code_uf"),names(shape))
  assert(length(code_column)>0,"Malha sem codigo de UF: code_state/UF/code_uf.")
  shape$uf_sigla <- UF_LABELS[match(as.integer(shape[[code_column[1L]]]),UF_CODES)]
  d <- dt[dominio=="UF" & renda=="ETT" & tipo=="T" & indicador=="parcela_dentro_pct" &
           ano %in% c(2012,2025), .(ano,painel,valor,EP,n_grupos,grupos_presentes)]
  # Cobertura racial por UF/ano: particoes incompletas ficam registradas na nota.
  cov_incompl <- d[n_grupos < 3L, .(ano,painel,n_grupos,grupos_presentes)]
  nota_geral <- "Cor: participação intragrupo (parcela dentro), não o nível do Theil."
  nota_ano <- function(y) {
    ic <- cov_incompl[ano==y]
    if (!nrow(ic)) return("partição racial completa nas 27 UFs")
    paste0("partição incompleta em ",
      paste0(ic$painel," (",ic$n_grupos," grupos: ",ic$grupos_presentes,")",collapse="; "),
      "; pontual preservada")
  }
  # Captions longos sao pre-quebrados (strwrap) porque o dispositivo PDF nao
  # quebra automaticamente: evita texto cortado na margem direita.
  wrap_cap <- function(s, w=95L) paste(strwrap(s, width=w), collapse="\n")
  cap_year <- function(y) wrap_cap(paste(nota_geral,paste0(y," — ",nota_ano(y),"."),
    "Fonte: PNAD Contínua – IBGE."))
  cap_todos <- wrap_cap(paste(nota_geral,
    paste0("2012 — ",nota_ano(2012),"; 2025 — ",nota_ano(2025),"."),
    "Fonte: PNAD Contínua – IBGE."))
  data.table::setnames(d,"painel","uf_sigla")
  geo <- merge(shape,as.data.frame(d),by="uf_sigla",all.x=FALSE)
  assert(nrow(geo)>0,"Join de UF no mapa falhou.")
  bins <- c(-Inf,92,94,96,98,Inf)
  # Cortes (-Inf,92],(92,94],(94,96],(96,98],(98,Inf]: sem lacunas nem sobreposicoes.
  geo$faixa <- cut(geo$valor,breaks=bins,
    labels=c("Até 92%","92–94%","94–96%","96–98%","98% ou mais"),include.lowest=TRUE)
  cols <- c("#FDF76A","#FFFF00","#FFC400","#FF8100","#F00000")
  pmap <- function(year=NULL) {
    x <- if (is.null(year)) geo else geo[geo$ano==year,]
    p <- ggplot2::ggplot(x) + ggplot2::geom_sf(ggplot2::aes(fill=faixa),
            colour="#242424",linewidth=.17) +
      ggplot2::scale_fill_manual(values=setNames(cols,levels(geo$faixa)),drop=FALSE,
        na.value="grey85",
        guide=ggplot2::guide_legend(keywidth=grid::unit(.35,"cm"),
             keyheight=grid::unit(.5,"cm"),title.position="top")) +
      ggplot2::coord_sf(datum=NA) +
      ggplot2::labs(title=if(is.null(year))"Participação intragrupo por UF — renda de todos os trabalhos"
        else paste("Participação intragrupo por UF — ETT,",year),
        subtitle="Decomposição racial em cada UF • 25–64 anos na força de trabalho.",
        caption=if(is.null(year)) cap_todos else cap_year(year),
        fill="Parcela dentro (%)") + base_stata() +
        ggplot2::theme(axis.text=ggplot2::element_blank(),axis.ticks=ggplot2::element_blank(),
                       panel.grid=ggplot2::element_blank(),legend.position="left",
                       plot.margin=ggplot2::margin(4,14,4,4))
    if (is.null(year)) p <- p + ggplot2::facet_wrap(~ano,nrow=1)
    p
  }
  save_figure(pmap(2012),"f07_mapa_2012",cfg,out,6.9,6.35,TRUE)
  save_figure(pmap(2025),"f07_mapa_2025",cfg,out,6.9,6.35,TRUE)
  save_figure(pmap(),"f07_mapas_2012_2025",cfg,out,12,6.5,TRUE)
}

make_figures <- function(all,cfg,out) {
  require_packages(c("ggplot2","ggthemes","patchwork","data.table"))
  dt <- get_tidy(all)
  assert(nrow(dt)>0,"Nao existem resultados do perfil 'figuras' para criar os graficos.")
  if (!2025 %in% dt$ano) log_info("2025 ausente: figuras transversais nao podem ser feitas.")
  if (2025 %in% dt$ano) {
    make_f01(dt,cfg,out)
    make_domains(dt,cfg,out)
    make_f08(dt,cfg,out)
    make_f09(dt,cfg,out)
  }
  if (length(unique(dt$ano)) >= 2L) {
    make_f02(dt,cfg,out); make_f03(dt,cfg,out)
  }
  if (all(c(2012,2025) %in% dt$ano)) make_maps(dt,cfg,out)
  invisible(TRUE)
}
