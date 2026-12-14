# Funcoes adicionais. Nao alteram as rotinas fornecidas nem o estimando principal.
keys_pessoa <- c("Ano","Trimestre","UF","UPA","V1008","V1014","V2003")
map_renda <- c(ETP="VD4017",ETT="VD4020",ETF="VD4022",EDTPC="VD5002",ETRPC="VD4020",HTRPC="VD4019")
expected3 <- c("Brancos","Negros","Indigenas")
expected5 <- c("Branca","Preta","Amarela","Parda","Indigena")
mask_ok <- function(x) !is.na(x) & x
pct <- function(x,y) {
  z <- 100*x/y; z[!is.finite(z) | rep_len(y,length(z))<=0] <- NA_real_; z
}
# Peso bruto do desenho; Kish e diagnostico de pesos, nao tamanho efetivo por variancia.
metrics <- function(d,m,cfg) {
  m <- mask_ok(m); w <- d$peso[m]; h <- d[[cfg$stratification]][m]
  u <- paste(h,d[[cfg$psu]][m],sep=":")
  list(n=sum(m),pop=sum(w),Kish=if(length(w)) sum(w)^2/sum(w^2) else NA_real_,
       UPAs=length(unique(u)),estratos=length(unique(h)))
}
# Estados mutuamente exclusivos. Se flag ausente, NA original e zero recodificado
# nao podem ser distinguidos: nunca chamar automaticamente de NA original.
income_status <- function(d,v) {
  x <- as.numeric(d[[v]]); f <- paste0("flag_zero_original_",v)
  flag <- if(f %in% names(d)) as.logical(d[[f]]) else rep(NA,nrow(d))
  out <- rep("NA_sem_historico_zero",length(x))
  out[is.na(x) & !is.na(flag) & !flag] <- "NA_sem_flag_zero"
  out[!is.na(x) & !is.finite(x)] <- "nao_finito"
  out[is.finite(x) & x<0] <- "negativo_observado"
  out[is.finite(x) & x==0] <- "zero_observado"
  out[is.finite(x) & x>0] <- "positivo"
  out[is.na(x) & flag %in% TRUE] <- "zero_recodificado_flag"
  # Flag incompatível com valor positivo/negativo: manter classe observada e registrar conflito separadamente.
  out
}
raw_audit <- function(d,year) {
  rbindlist(lapply(unique(map_renda),function(v) {
    z <- income_status(d,v); f <- paste0("flag_zero_original_",v)
    flag <- if(f %in% names(d)) as.logical(d[[f]]) else rep(NA,nrow(d))
    data.table(ano=year,variavel=v,raca5=ifelse(is.na(d$raca5),"Invalida/ausente",d$raca5),
               estado=z,peso=d$peso,flag_conhecida=!is.na(flag),
               conflito=flag %in% TRUE & !is.na(d[[v]]) & as.numeric(d[[v]])!=0)[,
      .(n=.N,pop=sum(peso),n_flag_conhecida=sum(flag_conhecida),n_conflito=sum(conflito)),
      by=.(ano,variavel,raca5,estado)]
  }))
}
# Reconstituir a regra domiciliar, inclusive falhas simultaneas; nao imputar zero.
household_info <- function(d) {
  d[elegivel_domicilio==TRUE, {
    a <- !is.na(idade) & idade>=14
    .(n_moradores=.N,n_adultos=sum(a),idade_ausente=anyNA(idade),
      n_adultos_sem_ETT=sum(a & !all_positive(ETT)),
      n_adultos_sem_HT=sum(a & !all_positive(trabalho_habitual)),
      n_adultos_fora_forca=sum(a & !dentro_forca),
      n_adultos_sem_ocupacao=sum(a & !VD4002_audit %in% 1),
      n_adultos_zero_ETT=sum(a & status_ETT %in% c("zero_observado","zero_recodificado_flag")),
      n_adultos_NA_ETT=sum(a & status_ETT %in% c("NA_sem_historico_zero","NA_sem_flag_zero")),
      ETRPC=ETRPC[1],HTRPC=HTRPC[1])
  },by=id_dom]
}
# Sequencia de filtros: dominio territorial/sociodemografico, idade, forca,
# elegibilidade por conceito, raca valida, renda positiva. Perdas exclusivas.
flow_table <- function(d,dm,profile,rent,year,cfg) {
  # dm$mask ja inclui idade/forca no perfil figuras. Reconstruir dominio bruto
  # para separar as perdas de idade e forca, sem alterar o mask final original.
  geo <- if(dm$kind=="Brasil") rep(TRUE,nrow(d)) else if(dm$kind=="UF") d$uf_sigla==dm$name else d[[dm$kind]]==dm$name
  eligible <- if(rent %in% c("ETP","ETT","ETF")) d$universo_trabalho else d$universo_domicilio
  age <- if(profile=="figuras") !is.na(d$idade)&d$idade>=25&d$idade<=64 else rep(TRUE,nrow(d))
  force <- if(profile=="figuras") d$dentro_forca else rep(TRUE,nrow(d))
  m <- list(rep(TRUE,nrow(d)),mask_ok(geo),mask_ok(geo)&age,mask_ok(geo)&age&force)
  m[[5]] <- m[[4]] & eligible; m[[6]] <- m[[5]] & !is.na(d$raca3); m[[7]] <- m[[6]] & all_positive(d[[rent]])
  stopifnot(identical(which(m[[7]]),which(mask_ok(dm$mask & eligible & !is.na(d$raca3) & all_positive(d[[rent]])))))
  labels <- c("01_base_anual","02_dominio","03_idade","04_forca_trabalho","05_elegibilidade_conceito","06_raca_valida","07_renda_positiva")
  # Nao usar amostra individual para estimar numero de domicilios ponderados.
  strata <- list(Total=rep(TRUE,nrow(d)))
  for(g in c(expected3,"Invalida/ausente")) strata[[g]] <- if(g=="Invalida/ausente") is.na(d$raca3) else mask_ok(d$raca3==g)
  rbindlist(lapply(names(strata),function(g) {
    a <- rbindlist(lapply(m,function(z) data.table(n=sum(z&strata[[g]]),pop=sum(d$peso[z&strata[[g]]]))))
    a[, `:=`(etapa=labels,grupo=g,n_perdido=c(NA_real_,-diff(n)),pop_perdida=c(NA_real_,-diff(pop)),retencao_base_pct=pct(pop,pop[1]),retencao_elegiveis_pct=ifelse(seq_len(.N)>=5,pct(pop,pop[5]),NA_real_))]
    a[, `:=`(ano=year,perfil=profile,renda=rent,dominio=dm$kind,painel=dm$name)]
    a
  }))
}
# Motivos de perda no ultimo filtro, condicionais a raca valida e elegibilidade.
reason_table <- function(d,mask,rent,year,profile,dm) {
  status <- if(rent %in% c("ETRPC","HTRPC")) d[[paste0("motivo_",rent)]] else income_status(d,map_renda[[rent]])
  status[all_positive(d[[rent]])] <- "positivo"
  status[!all_positive(d[[rent]]) & status=="positivo"] <- "nao_positivo_apos_preparo"
  z <- data.table(grupo=d$raca3,estado=status,peso=d$peso)[which(mask_ok(mask)&!is.na(d$raca3))]
  z <- z[,.(n=.N,pop=sum(peso)),by=.(grupo,estado)]
  z[,`:=`(ano=year,perfil=profile,renda=rent,dominio=dm$kind,painel=dm$name)]
  z
}
coverage_table <- function(d,mask,rent,year,profile,dm,cfg) {
  good <- mask_ok(mask)&all_positive(d[[rent]])&!is.na(d$raca3)
  out <- rbindlist(lapply(c("Total",expected3,expected5),function(g) {
    gg <- if(g=="Total") rep(TRUE,nrow(d)) else if(g %in% expected3) mask_ok(d$raca3==g) else mask_ok(d$raca5==g)
    z <- metrics(d,good&gg,cfg); b <- metrics(d,mask&gg,cfg)
    as.data.table(c(list(grupo=g,particao=if(g=="Total") "total" else if(g %in% expected3) "3" else "5",n_base=b$n,pop_base=b$pop,retencao_pct=pct(z$pop,b$pop)),z))
  }))
  out[,`:=`(ano=year,perfil=profile,renda=rent,dominio=dm$kind,painel=dm$name,alerta=fcase(n==0,"grupo_ausente",n==1,"uma_observacao; Theil interno nao informativo",UPAs<2,"menos_de_duas_UPAs",n<30|(!is.na(Kish)&Kish<30),"suporte_reduzido",default=""))]
  out
}
# Decomposicao pontual usando os mesmos momentos da rotina original.
point_decomp <- function(d,y,race,mask) {
  good <- mask_ok(mask)&all_positive(y)&!is.na(race)
  if(!any(good)) return(NULL)
  z <- data.table(grupo=race[good],y=y[good],w=d$peso[good])[,.(W=sum(w),S=sum(w*y),Q=sum(w*y*log(y)),H=sum(w*log(y))),by=grupo][order(grupo)]
  a <- moment_indices_and_gradients(as.vector(t(as.matrix(z[,.(W,S,Q,H)]))))
  rbindlist(lapply(c("T","L"),function(k) data.table(tipo=k,indicador=names(a[[k]]$values),valor=unname(a[[k]]$values))))
}
# Diagnostico de selecao: mesmos moradores de referencia, ETRPC disponivel vs nao.
selection_table <- function(d,year,profile,cfg) {
  b <- if(profile=="figuras") d$universo_figuras else rep(TRUE,nrow(d))
  b <- b & d$universo_domicilio & !is.na(d$raca3)
  z <- d[which(b),.(peso,raca3,raca5,sexo,idade,superior,area,uf_sigla,ETT,EDTPC,ETRPC,HTRPC,id_dom)]
  z[,selecao:=ifelse(all_positive(ETRPC),"Incluido","Excluido")]
  rbindlist(lapply(c("Total","raca3","raca5","sexo","superior","area","uf_sigla"),function(v){
    z[,categoria:=if(v=="Total") "Total" else ifelse(is.na(get(v)),"Ausente",as.character(get(v)))]
    z[,.(n=.N,pop=sum(peso),n_domicilios_distintos=uniqueN(id_dom),
         idade_media=weighted.mean(idade,peso,na.rm=TRUE),
         n_ETT_positiva=sum(all_positive(ETT)),
         media_ETT=if(any(all_positive(ETT))) weighted.mean(ETT[all_positive(ETT)],peso[all_positive(ETT)]) else NA_real_,
         media_EDTPC=if(any(all_positive(EDTPC))) weighted.mean(EDTPC[all_positive(EDTPC)],peso[all_positive(EDTPC)]) else NA_real_),by=.(categoria,selecao)][,`:=`(ano=year,perfil=profile,dimensao=v)]
  }))
}
