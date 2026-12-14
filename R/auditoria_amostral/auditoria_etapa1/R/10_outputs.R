# Auditoria Etapa 1 -- figuras no padrão visual de 05_plots.R.
# Substitui R/10_outputs.R ou pode ser usado isoladamente sobre CSVs existentes.
# Não altera estimativas, amostras, pesos, intervalos ou tabelas de entrada.

AUD_INCOME <- c('ETP','ETT','ETF','ETRPC','EDTPC')
AUD_GROUPS <- c('Brancos','Negros','Indigenas')
AUD_GROUP_LABELS <- c(Brancos='Brancos',Negros='Negros',Indigenas='Indígenas')
AUD_COMP <- c(entre='#A0A0A0',dentro='#B72A31',total='#4E6580')
AUD_INCOME_COL <- c(ETP='#B72A31',ETT='#A40000',ETF='#536981',ETRPC='#315177',EDTPC='#979797')
AUD_INCOME_LT <- c(ETP='solid',ETT='longdash',ETF='dotdash',ETRPC='dashed',EDTPC='twodash')
AUD_INCOME_SH <- c(ETP=16,ETT=17,ETF=15,ETRPC=18,EDTPC=1)
AUD_RACE_COL <- c(Brancos='#536981',Negros='#B72A31',Indigenas='#979797')
AUD_RACE_LT <- c(Brancos='solid',Negros='longdash',Indigenas='dashed')
AUD_RACE_SH <- c(Brancos=16,Negros=17,Indigenas=15)
AUD_PART_COL <- c(valor_3='#B72A31',valor_5='#536981')
AUD_PART_LABEL <- c(valor_3='3 grupos (principal)',valor_5='5 categorias (robustez)')
AUD_SAMPLE_COL <- c(propria='#B72A31',comum='#536981')
AUD_SAMPLE_LABEL <- c(propria='Amostra própria',comum='Amostra comum')
AUD_SEL_COL <- c(Incluido='#B72A31',Excluido='#A0A0A0')
AUD_SEL_LABEL <- c(Incluido='Incluídos',Excluido='Excluídos')
AUD_SOURCE <- 'Fonte: elaboração própria com os microdados da PNAD Contínua – IBGE.'
AUD_UNIVERSE <- 'Pessoas de 25–64 anos na força de trabalho; perfil principal.'
AUD_VISITS <- 'Faixa cinza: quinta visita em 2020–2021; primeira visita nos demais anos.'

audit_packages <- function() {
  pkgs <- c('data.table','ggplot2','ggthemes','scales')
  missing <- pkgs[!vapply(pkgs,requireNamespace,logical(1),quietly=TRUE)]
  if(length(missing)) stop('Instale os pacotes: ',paste(missing,collapse=', '),call.=FALSE)
}

# Mesma base_stata() de 05_plots.R; complementos apenas para evitar cortes.
audit_theme <- function() {
  ggthemes::theme_stata(base_size=11) +
    ggplot2::theme(plot.title=ggplot2::element_text(face='bold',size=14),
      plot.subtitle=ggplot2::element_text(size=10),
      legend.position='bottom', panel.grid.minor=ggplot2::element_blank(),
      plot.margin=ggplot2::margin(8,8,10,8),
      plot.caption=ggplot2::element_text(size=8,hjust=0),
      legend.title=ggplot2::element_text(size=10),
      legend.text=ggplot2::element_text(size=10))
}
# Os CSVs contêm percentuais na escala 0–100: não multiplicar novamente por 100.
audit_num <- function(acc=1) scales::label_number(accuracy=acc,decimal.mark=',',big.mark='.')
audit_wrap <- function(s,w=105L) paste(strwrap(s,width=w),collapse='\n')
audit_cap <- function(note='',w=105L) audit_wrap(paste(AUD_SOURCE,note),w)
audit_years <- function(d) {
  yrs <- sort(unique(d$ano[is.finite(d$ano)]))
  ggplot2::scale_x_continuous(breaks=yrs,labels=as.character(yrs))
}
audit_band <- function(d) {
  if(any(d$ano %in% 2020:2021)) ggplot2::geom_rect(
    data=data.frame(xmin=2019.5,xmax=2021.5,ymin=-Inf,ymax=Inf),
    ggplot2::aes(xmin=xmin,xmax=xmax,ymin=ymin,ymax=ymax),
    inherit.aes=FALSE,fill='grey85',alpha=.25)
  else NULL
}
audit_band_note <- function(d) if(any(d$ano %in% 2020:2021)) AUD_VISITS else ''
audit_income_order <- function(d) {
  d <- data.table::copy(d)
  d[,renda:=factor(renda,levels=AUD_INCOME)]
  d
}

# Somente figuras; nenhuma dependência de Parquet, survey ou PNADcIBGE.
make_audit_figures <- function(x,out,formats=c('PDF','PNG'),dpi=300) {
  audit_packages()
  required <- c('perdas','selecao_ETRPC','domicilios','robustez','amostra_comum','precisao','cobertura')
  missing <- setdiff(required,names(x))
  if(length(missing)) stop('Tabelas ausentes: ',paste(missing,collapse=', '))
  x <- lapply(x,function(d) data.table::copy(data.table::as.data.table(d)))
  formats <- unique(toupper(formats))
  if(!length(formats)||!all(formats %in% c('PDF','PNG','SVG'))) stop('Formatos: PDF, PNG ou SVG.')
  if('SVG' %in% formats && !requireNamespace('svglite',quietly=TRUE)) stop('Instale svglite para SVG.')
  target <- file.path(out,'graficos')
  dir.create(target,recursive=TRUE,showWarnings=FALSE)
  saved <- character()
  save_plot <- function(p,name,w=11,h=6.2) {
    for(fmt in formats) {
      path <- file.path(target,paste0(name,'.',tolower(fmt)))
      ggplot2::ggsave(path,plot=p,width=w,height=h,units='in',dpi=dpi,
                       bg='white',limitsize=FALSE)
      saved <<- c(saved,path)
    }
    message('Figura: ',name)
  }
  last <- max(x$perdas$ano,na.rm=TRUE)
  if(!is.finite(last)) stop('Ano de referência indisponível.')
  # 01: mesmas cores, traçados e símbolos da figura f03_cinco_series.
  b <- audit_income_order(x$perdas[perfil=='figuras' & dominio=='Brasil' &
          etapa=='07_renda_positiva' & grupo=='Total' & renda %in% AUD_INCOME])
  p <- ggplot2::ggplot(b,ggplot2::aes(ano,retencao_elegiveis_pct,colour=renda,linetype=renda,shape=renda)) +
    audit_band(b) + ggplot2::geom_line(linewidth=.8) + ggplot2::geom_point(size=1.7) +
    ggplot2::scale_colour_manual(values=AUD_INCOME_COL,breaks=AUD_INCOME) +
    ggplot2::scale_linetype_manual(values=AUD_INCOME_LT,breaks=AUD_INCOME) +
    ggplot2::scale_shape_manual(values=AUD_INCOME_SH,breaks=AUD_INCOME) +
    audit_years(b) + ggplot2::scale_y_continuous(labels=audit_num()) +
    ggplot2::labs(title='Retenção amostral por conceito de renda',subtitle=AUD_UNIVERSE,
      x=NULL,y='População ponderada retida (%)',colour=NULL,linetype=NULL,shape=NULL,
      caption=audit_cap(paste('Denominador: etapa 05, antes dos filtros de raça válida e renda positiva.',audit_band_note(b)))) + audit_theme()
  save_plot(p,'01_retencao_conceitos',12)

  # 02: fluxo horizontal, rótulos completos e contagem em pt-BR.
  stages <- c('01_base_anual'='Base anual','02_dominio'='Domínio de análise',
    '03_idade'='Restrição etária','04_forca_trabalho'='Força de trabalho',
    '05_elegibilidade_conceito'='Elegibilidade do conceito','06_raca_valida'='Classificação racial válida',
    '07_renda_positiva'='Rendimento positivo')
  b <- data.table::copy(x$perdas[ano==last & perfil=='figuras' & dominio=='Brasil' & renda=='ETT' & grupo=='Total'])
  b[,etapa:=factor(etapa,levels=rev(names(stages)),labels=unname(rev(stages)))]
  b[,final:=ifelse(etapa==stages[['07_renda_positiva']],'Final','Anterior')]
  p <- ggplot2::ggplot(b,ggplot2::aes(etapa,n,fill=final)) +
    ggplot2::geom_col(width=.65,colour='#292929',linewidth=.25) +
    ggplot2::geom_text(ggplot2::aes(label=audit_num()(n)),hjust=-.12,size=3.2,colour='#525252') +
    ggplot2::coord_flip() + ggplot2::scale_fill_manual(values=c(Final='#B72A31',Anterior='#4E6580'),guide='none') +
    ggplot2::scale_y_continuous(labels=audit_num(),expand=ggplot2::expansion(mult=c(0,.18))) +
    ggplot2::labs(title=paste('Fluxo de elegibilidade da ETT —',last),
      subtitle='Brasil • da base anual à amostra de rendimentos positivos.',x=NULL,y='Registros não ponderados',
      caption=audit_cap('As etapas de idade e força de trabalho delimitam a população de interesse.')) + audit_theme()
  save_plot(p,'02_fluxo_ETT')

  # 03: retenção racial por conceito (barras com contorno da monografia).
  b <- audit_income_order(x$perdas[ano==last & perfil=='figuras' & dominio=='Brasil' &
           etapa=='07_renda_positiva' & grupo %in% AUD_GROUPS])
  b[,grupo:=factor(grupo,levels=AUD_GROUPS)]
  p <- ggplot2::ggplot(b,ggplot2::aes(renda,retencao_elegiveis_pct,fill=grupo)) +
    ggplot2::geom_col(position=ggplot2::position_dodge(width=.78),width=.7,colour='#292929',linewidth=.25) +
    ggplot2::scale_fill_manual(values=AUD_RACE_COL,breaks=AUD_GROUPS,labels=AUD_GROUP_LABELS) +
    ggplot2::scale_y_continuous(labels=audit_num(),breaks=seq(0,100,20),expand=ggplot2::expansion(mult=c(0,.04))) +
    ggplot2::labs(title=paste('Retenção amostral por grupo racial —',last),subtitle=AUD_UNIVERSE,
      x=NULL,y='População ponderada retida (%)',fill=NULL,
      caption=audit_cap('Retenção calculada em relação à população de cada grupo elegível para o conceito.')) + audit_theme()
  save_plot(p,'03_retencao_racial')

  # 04: série de inclusão por raça. Denominador por ano e categoria.
  b <- data.table::copy(x$selecao_ETRPC[perfil=='figuras' & dimensao=='raca3' & categoria %in% AUD_GROUPS])
  b[,pct:=if(sum(pop)>0) 100*pop/sum(pop) else NA_real_,by=.(ano,categoria)]
  b <- b[selecao=='Incluido']; b[,categoria:=factor(categoria,levels=AUD_GROUPS)]
  p <- ggplot2::ggplot(b,ggplot2::aes(ano,pct,colour=categoria,linetype=categoria,shape=categoria)) +
    audit_band(b) + ggplot2::geom_line(linewidth=.8) + ggplot2::geom_point(size=1.7) +
    ggplot2::scale_colour_manual(values=AUD_RACE_COL,breaks=AUD_GROUPS,labels=AUD_GROUP_LABELS) +
    ggplot2::scale_linetype_manual(values=AUD_RACE_LT,breaks=AUD_GROUPS,labels=AUD_GROUP_LABELS) +
    ggplot2::scale_shape_manual(values=AUD_RACE_SH,breaks=AUD_GROUPS,labels=AUD_GROUP_LABELS) +
    audit_years(b) + ggplot2::scale_y_continuous(labels=audit_num()) +
    ggplot2::labs(title='Inclusão na renda domiciliar do trabalho construída',subtitle=AUD_UNIVERSE,
      x=NULL,y='População ponderada incluída (%)',colour=NULL,linetype=NULL,shape=NULL,
      caption=audit_cap(paste('ETRPC condicionada à renda positiva observada dos moradores elegíveis com 14 anos ou mais.',audit_band_note(b)))) + audit_theme()
  save_plot(p,'04_selecao_ETRPC',12)

  # 05: composição racial DENTRO de cada situação de inclusão.
  b <- data.table::copy(x$selecao_ETRPC[ano==last & perfil=='figuras' & dimensao=='raca3' & categoria %in% AUD_GROUPS])
  b[,pct:=if(sum(pop)>0) 100*pop/sum(pop) else NA_real_,by=selecao]
  b[,categoria:=factor(categoria,levels=AUD_GROUPS)]
  b[,selecao:=factor(selecao,levels=c('Excluido','Incluido'))]
  p <- ggplot2::ggplot(b,ggplot2::aes(categoria,pct,fill=selecao)) +
    ggplot2::geom_col(position=ggplot2::position_dodge(width=.75),width=.65,colour='#292929',linewidth=.25) +
    ggplot2::geom_text(ggplot2::aes(label=paste0(audit_num(.1)(pct),'%')),
      position=ggplot2::position_dodge(width=.75),vjust=-.45,size=3,colour='#525252',na.rm=TRUE) +
    ggplot2::scale_fill_manual(values=AUD_SEL_COL,labels=AUD_SEL_LABEL) +
    ggplot2::scale_x_discrete(labels=AUD_GROUP_LABELS) +
    ggplot2::scale_y_continuous(labels=audit_num(),expand=ggplot2::expansion(mult=c(0,.13))) +
    ggplot2::labs(title=paste('Composição racial dos incluídos e excluídos da ETRPC —',last),subtitle=AUD_UNIVERSE,
      x=NULL,y='Participação populacional ponderada (%)',fill=NULL,
      caption=audit_cap('As participações somam 100% dentro de cada situação de inclusão, salvo arredondamento.')) + audit_theme()
  save_plot(p,'05_composicao_ETRPC')

  # 06: contagem de domicílios, não população expandida.
  b <- x$domicilios[selecao=='Excluido']
  p <- ggplot2::ggplot(b,ggplot2::aes(ano,n_domicilios)) + audit_band(b) +
    ggplot2::geom_line(colour=AUD_COMP[['dentro']],linewidth=.8) +
    ggplot2::geom_point(colour=AUD_COMP[['dentro']],size=1.7) +
    audit_years(b) + ggplot2::scale_y_continuous(labels=audit_num()) +
    ggplot2::labs(title='Domicílios sem ETRPC calculável',subtitle='Contagem de domicílios distintos na base anual.',
      x=NULL,y='Domicílios (não ponderados)',
      caption=audit_cap(paste('A contagem não representa uma taxa de exclusão domiciliar.',audit_band_note(b)))) + audit_theme()
  save_plot(p,'06_domicilios_excluidos',12)

  for(k in c('T','L')) {
    # 07: duas partições na mesma amostra, com linhas e símbolos distintos.
    b <- x$robustez[perfil=='figuras' & dominio=='Brasil' & renda=='ETT' & tipo==k & indicador=='parcela_dentro_pct']
    z <- data.table::melt(b,id.vars='ano',measure.vars=c('valor_3','valor_5'),variable.name='particao',value.name='participacao')
    z[,particao:=factor(particao,levels=c('valor_3','valor_5'))]
    p <- ggplot2::ggplot(z,ggplot2::aes(ano,participacao,colour=particao,linetype=particao,shape=particao)) +
      audit_band(z) + ggplot2::geom_line(linewidth=.85) + ggplot2::geom_point(size=1.8) +
      ggplot2::scale_colour_manual(values=AUD_PART_COL,labels=AUD_PART_LABEL) +
      ggplot2::scale_linetype_manual(values=c(valor_3='solid',valor_5='dashed'),labels=AUD_PART_LABEL) +
      ggplot2::scale_shape_manual(values=c(valor_3=16,valor_5=1),labels=AUD_PART_LABEL) +
      audit_years(z) + ggplot2::scale_y_continuous(labels=audit_num(.1)) +
      ggplot2::labs(title=paste('Sensibilidade à partição racial — Theil',k),subtitle=paste('ETT •',AUD_UNIVERSE),
        x=NULL,y='Parcela dentro dos grupos (%)',colour=NULL,linetype=NULL,shape=NULL,
        caption=audit_cap(paste('Mesmos indivíduos, rendimentos e pesos; eixo ampliado; estimativas pontuais.',audit_band_note(z)))) + audit_theme()
    save_plot(p,paste0('07_robustez_',k),12)

    # 08: diferença assinada (cinco menos três). Nada é convertido em módulo.
    b <- audit_income_order(x$robustez[ano==last & perfil=='figuras' & dominio=='Brasil' & tipo==k & indicador=='parcela_dentro_pct'])
    p <- ggplot2::ggplot(b,ggplot2::aes(renda,diferenca_5_menos_3)) +
      ggplot2::geom_hline(yintercept=0,colour='#555555',linewidth=.4) +
      ggplot2::geom_col(fill=AUD_COMP[['dentro']],width=.65,colour='#292929',linewidth=.25) +
      ggplot2::geom_text(ggplot2::aes(label=audit_num(.0001)(diferenca_5_menos_3)),
                         vjust=1.3,size=3.2,colour='#525252',na.rm=TRUE) +
      ggplot2::scale_y_continuous(labels=audit_num(.01),expand=ggplot2::expansion(mult=c(.18,.08))) +
      ggplot2::labs(title=paste('Efeito da partição mais detalhada — Theil',k,last),subtitle=AUD_UNIVERSE,
        x=NULL,y='Diferença: cinco menos três (p.p.)',
        caption=audit_cap('Diferença entre participações intragrupo, em pontos percentuais.')) + audit_theme()
    save_plot(p,paste0('08_efeito_agregacao_',k))

    # 09: pontos das duas amostras. A tabela não contém IC para a amostra comum.
    b <- audit_income_order(x$amostra_comum[ano==last & perfil=='figuras' & tipo==k & indicador=='parcela_dentro_pct'])
    b[,amostra:=factor(amostra,levels=c('propria','comum'))]
    p <- ggplot2::ggplot(b,ggplot2::aes(renda,valor,colour=amostra,shape=amostra)) +
      ggplot2::geom_point(position=ggplot2::position_dodge(width=.4),size=2.8) +
      ggplot2::scale_colour_manual(values=AUD_SAMPLE_COL,labels=AUD_SAMPLE_LABEL) +
      ggplot2::scale_shape_manual(values=c(propria=16,comum=17),labels=AUD_SAMPLE_LABEL) +
      ggplot2::scale_y_continuous(labels=audit_num(.1)) +
      ggplot2::labs(title=paste('Amostra própria versus comum — Theil',k,last),subtitle=AUD_UNIVERSE,
        x=NULL,y='Parcela dentro dos grupos (%)',colour=NULL,shape=NULL,
        caption=audit_cap('Amostra comum: interseção dos cinco conceitos. Estimativas pontuais; diferenças não testadas. Eixo ampliado.')) + audit_theme()
    save_plot(p,paste0('09_amostra_comum_',k))

    # 10: imita f08_uf_incerteza, mantendo avisos de cobertura incompleta.
    b <- data.table::copy(x$precisao[ano==last & perfil=='figuras' & dominio=='UF' & renda=='ETT' & tipo==k &
                indicador=='parcela_dentro_pct' & is.finite(valor)])
    br <- x$precisao[ano==last & perfil=='figuras' & dominio=='Brasil' & renda=='ETT' & tipo==k &
                indicador=='parcela_dentro_pct',valor][1L]
    if(nrow(b)) {
      b[,painel:=factor(painel,levels=unique(as.character(painel[order(valor)])))]
      b[,cobertura_racial:=as.character(cobertura_racial)]
      # Mantém limites originais inclusive quando excedem 100%; não inventa IC.
      ci <- b[is.finite(IC95_inf)&is.finite(IC95_sup)]
      missing_ci <- nrow(b)-nrow(ci)
      covs <- unique(b$cobertura_racial[!is.na(b$cobertura_racial)])
      palette <- c('3/3'='#B72A31','2/3'='#536981','1/3'='#979797','0/3'='#A0A0A0')
      labels <- c('3/3'='3 de 3 grupos','2/3'='2 de 3 grupos','1/3'='1 de 3 grupos','0/3'='0 de 3 grupos')
      p <- ggplot2::ggplot(b,ggplot2::aes(valor,painel,colour=cobertura_racial)) +
        {if(is.finite(br)) ggplot2::geom_vline(xintercept=br,linetype='dotted',colour='#555555')} +
        ggplot2::geom_errorbar(data=ci,ggplot2::aes(xmin=IC95_inf,xmax=IC95_sup),orientation='y',width=.1,linewidth=.55) +
        ggplot2::geom_point(size=1.9) +
        ggplot2::scale_colour_manual(values=palette,labels=labels,na.value='#979797',guide=if(length(covs)==1L && !anyNA(b$cobertura_racial) && identical(covs,'3/3')) 'none' else 'legend') +
        ggplot2::scale_x_continuous(labels=audit_num(1),expand=ggplot2::expansion(mult=c(.04,.07))) +
        ggplot2::labs(title=paste('Participação intragrupo por UF — Theil',k,last),
          subtitle='ETT • IC95% por linearização de Taylor; limites não truncados.',x='Parcela dentro dos grupos (%)',y=NULL,colour='Cobertura racial',
          caption=audit_cap(paste(if(is.finite(br)) paste0('Linha pontilhada: Brasil (',audit_num(.01)(br),'%).') else '',
            if(length(covs)==1L && !anyNA(b$cobertura_racial) && identical(covs,'3/3')) 'Três grupos observados em todas as UFs.' else 'A cor informa os grupos observados.',
            if(missing_ci) paste0(missing_ci,' ponto(s) sem IC95% disponível.') else '',
            'Ordenação descritiva; diferenças não testadas.'),w=80)) + audit_theme()
      save_plot(p,paste0('10_precisao_UF_',k),8.5,10.5)
    }
  }

  # 11: mapa de calor no azul acinzentado da monografia; n original nas células.
  b <- data.table::copy(x$cobertura[ano==last & perfil=='figuras' & dominio=='UF' & renda=='ETT' & particao=='3' & grupo %in% AUD_GROUPS])
  if(nrow(b)) {
    b[,grupo:=factor(grupo,levels=rev(AUD_GROUPS))]
    b[,painel:=factor(painel,levels=sort(unique(as.character(painel))))]
    b[,log_n:=log10(n+1)]
    p <- ggplot2::ggplot(b,ggplot2::aes(painel,grupo,fill=log_n)) +
      ggplot2::geom_tile(colour='white',linewidth=.4) +
      ggplot2::geom_text(ggplot2::aes(label=audit_num()(n)),colour='#292929',size=2.8,na.rm=TRUE) +
      ggplot2::scale_fill_gradient(low='#F4F4F4',high='#8299B2',na.value='grey85') +
      ggplot2::scale_y_discrete(labels=AUD_GROUP_LABELS) +
      ggplot2::labs(title=paste('Cobertura racial por unidade da Federação —',last),
        subtitle='ETT • número de observações não ponderadas por grupo racial e UF.',x=NULL,y=NULL,fill='log10(n + 1)',
        caption=audit_cap('A escala de cor é logarítmica; os rótulos mostram as contagens originais. Presença não implica precisão.')) + audit_theme() +
      ggplot2::theme(panel.grid=ggplot2::element_blank(),axis.text.x=ggplot2::element_text(angle=0,size=9))
    save_plot(p,'11_cobertura_UF',14,4.6)
  }

  # 12: só existe quando houve comparação efetiva com pesos oficiais.
  if('pesos_UF' %in% names(x) && 'dif_pop_pct' %in% names(x$pesos_UF)) {
    b <- x$pesos_UF[is.finite(dif_pop_pct)]
    if(nrow(b)) {
      p <- ggplot2::ggplot(b,ggplot2::aes(ano,dif_pop_pct,group=UF)) +
        ggplot2::geom_hline(yintercept=0,colour='#555555',linetype='dotted') +
        ggplot2::geom_line(colour='#536981',alpha=.5,linewidth=.65) +
        ggplot2::geom_point(colour='#B72A31',size=1.1,alpha=.65) +
        audit_years(b) + ggplot2::scale_y_continuous(labels=audit_num(.01)) +
        ggplot2::labs(title='Diferença dos totais ponderados — Parquet e IBGE',
          subtitle='Comparação por unidade da Federação e ano.',x=NULL,y='Diferença relativa (%)',
          caption=audit_cap('Concordância agregada não substitui a comparação registro a registro.')) + audit_theme()
      save_plot(p,'12_pesos_UF',12)
    }
  }
  if(!any(grepl('12_pesos_UF',saved,fixed=TRUE))) message('12_pesos_UF não gerado: comparação oficial indisponível.')
  invisible(saved)
}

# Compatibilidade com run_auditoria.R. Consolidação e tabelas originais mantidas.
consolidate <- function(out,years) {
  dirs <- list.dirs(file.path(out,'anuais'),recursive=FALSE,full.names=TRUE)
  res <- setNames(lapply(dirs,function(p) {
    files <- file.path(p,paste0(years,'.csv')); files <- files[file.exists(files)]
    x <- data.table::rbindlist(lapply(files,function(f) data.table::fread(f,encoding='UTF-8')),fill=TRUE)
    if(ncol(x)) write_csv(x,file.path(out,'tabelas',paste0(basename(p),'.csv')))
    x
  }),basename(dirs))
  res
}
make_outputs <- function(x,out) {
  # Recortes originais para leitura e apêndice, sem modificar critérios.
  write_csv(x$precisao[perfil=='figuras'&renda=='ETT'&indicador=='parcela_dentro_pct'],file.path(out,'tabelas','apendice_precisao_ETT.csv'))
  write_csv(x$robustez[perfil=='figuras'&dominio=='Brasil'&indicador=='parcela_dentro_pct'],file.path(out,'tabelas','apendice_robustez_nacional.csv'))
  write_csv(x$perdas[perfil=='figuras'&dominio=='Brasil'],file.path(out,'tabelas','apendice_perdas_nacional.csv'))
  write_csv(x$cobertura[n==0|n==1|UPAs<2|(!is.na(Kish)&Kish<30)],file.path(out,'tabelas','alertas_cobertura.csv'))
  write_csv(x$precisao[status_EP!='calculado'|(!is.na(CV_pct)&CV_pct>30)],file.path(out,'tabelas','alertas_precisao.csv'))
  make_audit_figures(x,out)
}

# Execução avulsa: recebe ZIP de tabelas, pasta tabelas, pasta da execução,
# ou qualquer CSV dentro da pasta tabelas. Nunca escreve nos CSVs originais.
regerar_graficos <- function(entrada=NULL,saida=NULL,formats=c('PDF','PNG'),dpi=300) {
  audit_packages()
  if(is.null(entrada)) {message('Selecione tabelas(1).zip OU perdas.csv da auditoria.'); entrada <- file.choose()}
  entrada <- normalizePath(entrada,winslash='/',mustWork=TRUE)
  wanted <- c('perdas','selecao_ETRPC','domicilios','robustez','amostra_comum','precisao','cobertura','pesos_UF')
  if(dir.exists(entrada)) {
    pasta <- if(dir.exists(file.path(entrada,'tabelas'))) file.path(entrada,'tabelas') else entrada
    parent <- if(basename(pasta)=='tabelas') dirname(pasta) else pasta
  } else if(grepl('[.]zip$',entrada,ignore.case=TRUE)) {
    entries <- utils::unzip(entrada,list=TRUE)$Name
    selected <- entries[basename(entries) %in% paste0(wanted,'.csv')]
    if(anyDuplicated(basename(selected))) stop('O ZIP possui CSVs duplicados com o mesmo nome.')
    pasta <- tempfile('auditoria_csv_'); dir.create(pasta)
    on.exit(unlink(pasta,recursive=TRUE),add=TRUE)
    if(length(selected)) utils::unzip(entrada,files=selected,exdir=pasta,junkpaths=TRUE)
    parent <- dirname(entrada)
  } else {
    pasta <- dirname(entrada)
    parent <- if(basename(pasta)=='tabelas') dirname(pasta) else pasta
  }
  paths <- setNames(file.path(pasta,paste0(wanted,'.csv')),wanted)
  missing <- setdiff(wanted[file.exists(paths)==FALSE],'pesos_UF')
  if(length(missing)) stop('CSV(s) ausente(s): ',paste(missing,collapse=', '))
  paths <- paths[file.exists(paths)]
  x <- lapply(paths,function(f) data.table::fread(f,encoding='UTF-8'))
  if(is.null(saida)) saida <- file.path(parent,paste0('graficos_padrao_monografia_',format(Sys.time(),'%Y%m%d_%H%M%S'),'_',Sys.getpid()))
  if(dir.exists(saida) && length(list.files(saida,all.files=TRUE,no..=TRUE))) stop('A pasta de saída já contém arquivos; escolha uma nova pasta.')
  dir.create(saida,recursive=TRUE,showWarnings=FALSE)
  saved <- make_audit_figures(x,saida,formats,dpi)
  message(length(saved),' arquivos salvos em: ',normalizePath(file.path(saida,'graficos'),winslash='/'))
  invisible(saved)
}
