run_audit_year <- function(year,cfg,def,out) {
  log_info('Auditoria: ',year)
  raw <- read_year(cfg,year)
  src <- attr(raw,'source_info'); src$ano <- year
  src$visita <- unname(cfg$visits[as.character(year)])
  src$visita_interna_verificada <- 'V1016' %in% names(raw)
  src$modificado <- as.character(file.info(parquet_path(cfg,year))$mtime)
  write_csv(src,file.path(out,'proveniencia',paste0('parquet_',year,'.csv')))
  # Verificacao oficial independente; falha nao substitui arquivo local.
  pw <- verify_weights(raw,year,cfg,out,verify_official)
  obj <- prepare_year(raw,def,cfg,year); d <- obj$data; rm(raw)
  write_csv(obj$zeros,file.path(out,'proveniencia',paste0('zeros_originais_',year,'.csv')))
  d[,status_ETT:=income_status(d,'VD4020')]
  d[,VD4002_audit:=as_int_code(VD4002,'VD4002')]
  hh <- household_info(d); ix <- match(d$id_dom,hh$id_dom)
  for(rent in c('ETRPC','HTRPC')) {
    nn <- if(rent=='ETRPC') hh$n_adultos_sem_ETT else hh$n_adultos_sem_HT
    hreason <- fcase(hh$idade_ausente,'idade_ausente',hh$n_adultos==0,'sem_adulto_14mais',nn>0,'adulto_sem_renda_positiva',default='positivo')
    reason <- hreason[ix]; reason[!d$elegivel_domicilio] <- 'morador_nao_elegivel'
    reason[is.na(reason)] <- 'domicilio_sem_morador_elegivel'
    set(d,j=paste0('motivo_',rent),value=reason)
    assert(all(all_positive(d[[rent]])==(reason=='positivo')),paste('Reconstrucao domiciliar divergente:',rent,year))
  }
  # Domicilios distintos nao ponderados; sem IDs no output publicado.
  hh[,selecao:=ifelse(all_positive(ETRPC),'Incluido','Excluido')]
  hs <- hh[,.(n_domicilios=.N,n_moradores=sum(n_moradores),n_adultos=sum(n_adultos),
          n_idade_ausente=sum(idade_ausente),n_sem_adulto=sum(n_adultos==0),
          n_com_adulto_sem_ETT=sum(n_adultos_sem_ETT>0),n_com_adulto_fora_forca=sum(n_adultos_fora_forca>0),
          n_com_adulto_sem_ocupacao=sum(n_adultos_sem_ocupacao>0),n_com_adulto_zero_ETT=sum(n_adultos_zero_ETT>0),
          n_com_adulto_NA_ETT=sum(n_adultos_NA_ETT>0)),by=selecao][,ano:=year]
  # Razoes sobrepostas na tabela domiciliar; fluxos de pessoas sao exclusivos.
  # VD4002 pode vir como texto com zero a esquerda: nao usado para definir elegibilidade.
  plan <- make_design(d[,unique(c(cfg$weight,cfg$psu,cfg$stratification)),with=FALSE],cfg)
  losses <- reasons <- covers <- prec <- groups <- robust <- selections <- common <- errors <- list()
  for(profile in cfg$profiles) {
    selections[[profile]] <- selection_table(d,year,profile,cfg)
    ds <- domain_masks(d,profile); rr <- concepts(profile)
    b <- if(profile=='figuras') d$universo_figuras else rep(TRUE,nrow(d))
    mcommon <- b & d$universo_trabalho & d$universo_domicilio & !is.na(d$raca3)
    for(rent in rr) mcommon <- mcommon & all_positive(d[[rent]])
    for(rent in rr) {
      y <- d[[rent]]; eligible <- if(rent %in% c('ETP','ETT','ETF')) d$universo_trabalho else d$universo_domicilio
      # Comparacao dos conceitos no mesmo universo de pessoas: nao altera resultado principal.
      for(sample_name in c('propria','comum')) {
        mm <- if(sample_name=='comum') mcommon else b&eligible&!is.na(d$raca3)&all_positive(y)
        zz <- point_decomp(d,y,d$raca3,mm)
        if(!is.null(zz)) common[[length(common)+1L]] <- zz[,`:=`(ano=year,perfil=profile,renda=rent,amostra=sample_name,n=sum(mm),pop=sum(d$peso[mm]))]
      }
      for(dm in ds) {
        mask <- mask_ok(dm$mask & eligible)
        key <- paste(profile,rent,dm$kind,dm$name,sep='/')
        losses[[length(losses)+1L]] <- flow_table(d,dm,profile,rent,year,cfg)
        reasons[[length(reasons)+1L]] <- reason_table(d,mask,rent,year,profile,dm)
        covers[[length(covers)+1L]] <- coverage_table(d,mask,rent,year,profile,dm,cfg)
        assert(identical(is.na(d$raca3),is.na(d$raca5)),'Particoes raciais nao possuem mesma elegibilidade.')
        p3 <- point_decomp(d,y,d$raca3,mask); p5 <- point_decomp(d,y,d$raca5,mask)
        if(is.null(p3)) {
          errors[[length(errors)+1L]] <- data.table(ano=year,chave=key,rotina='decomposicao',mensagem='dominio sem observacoes elegiveis'); next
        }
        delta <- merge(p3,p5,by=c('tipo','indicador'),suffixes=c('_3','_5'))
        delta[,diferenca_5_menos_3:=valor_5-valor_3]
        assert(all(abs(delta[indicador=='total',diferenca_5_menos_3])<1e-8),'Indice total mudou entre particoes.')
        assert(all(delta[indicador=='entre',diferenca_5_menos_3]>=-1e-8),'Entre grupos diminuiu apos refinamento.')
        rs <- tryCatch(taylor_decomposition(plan,y,d$raca3,mask,year,rent,profile,dm$kind,dm$name,cfg),error=function(e)e)
        if(inherits(rs,'error')||is.null(rs)) {
          errors[[length(errors)+1L]] <- data.table(ano=year,chave=key,rotina='Taylor3',mensagem=if(is.null(rs)) 'NULL' else conditionMessage(rs))
          rr3 <- copy(p3)[,`:=`(ano=year,perfil=profile,renda=rent,dominio=dm$kind,painel=dm$name,EP=NA_real_,IC95_inf=NA_real_,IC95_sup=NA_real_,status_EP='nao_identificavel',avisos='falha_Taylor')]
        } else {
          rr3 <- rs$summary
          cmp <- merge(p3,rr3[,.(tipo,indicador,valor_taylor=valor)],by=c("tipo","indicador"))
          assert(all(abs(cmp$valor-cmp$valor_taylor)<1e-7,na.rm=TRUE),paste("Ponto e Taylor divergentes:",key))
          groups[[length(groups)+1L]] <- rs$group_details
        }
        rr3[,CV_pct:=ifelse(is.finite(valor)&abs(valor)>1e-12,100*EP/abs(valor),NA_real_)]
        rr3[,alerta_CV:=ifelse(is.na(CV_pct),'CV_indefinido',ifelse(CV_pct>30,'CV_maior_30',''))]
        # Cobertura parcial nao suprime valor pontual.
        rr3[,cobertura_racial:=paste0(length(unique(d$raca3[mask&all_positive(y)&!is.na(d$raca3)])),'/3')]
        prec[[length(prec)+1L]] <- rr3
        delta <- merge(delta,rr3[,.(tipo,indicador,EP_3=EP,IC95_inf_3=IC95_inf,IC95_sup_3=IC95_sup)],by=c('tipo','indicador'),all.x=TRUE)
        delta[,`:=`(EP_5=NA_real_,IC95_inf_5=NA_real_,IC95_sup_5=NA_real_,status_EP_5='nao_solicitado')]
        if(dm$kind=='Brasil'||robust_taylor_all) {
          rs5 <- tryCatch(taylor_decomposition(plan,y,d$raca5,mask,year,rent,profile,dm$kind,dm$name,cfg),error=function(e)e)
          if(!inherits(rs5,'error')&&!is.null(rs5)) {
            ss <- rs5$summary; delta[ss,on=.(tipo,indicador),`:=`(EP_5=i.EP,IC95_inf_5=i.IC95_inf,IC95_sup_5=i.IC95_sup,status_EP_5=i.status_EP)]
          } else {
            delta[,status_EP_5:='falha_Taylor']; errors[[length(errors)+1L]] <- data.table(ano=year,chave=key,rotina='Taylor5',mensagem=if(is.null(rs5)) 'NULL' else conditionMessage(rs5))
          }
        }
        good <- mask&all_positive(y)&!is.na(d$raca3)
        delta[,`:=`(ano=year,perfil=profile,renda=rent,dominio=dm$kind,painel=dm$name,n=sum(good),pop=sum(d$peso[good]),n_grupos3=uniqueN(d$raca3[good]),n_grupos5=uniqueN(d$raca5[good]))]
        robust[[length(robust)+1L]] <- delta
      }
    }
  }
  all <- list(perdas=rbindlist(losses,fill=TRUE),motivos=rbindlist(reasons,fill=TRUE),
    cobertura=rbindlist(covers,fill=TRUE),precisao=rbindlist(prec,fill=TRUE),grupos=rbindlist(groups,fill=TRUE),
    robustez=rbindlist(robust,fill=TRUE),selecao_ETRPC=rbindlist(selections,fill=TRUE),
    amostra_comum=rbindlist(common,fill=TRUE),domicilios=hs,rendas_originais=raw_audit(d,year),
    pesos=pw$resumo,pesos_UF=pw$uf,erros=if(length(errors)) rbindlist(errors,fill=TRUE) else data.table(ano=integer(),chave=character(),rotina=character(),mensagem=character()))
  for(nm in names(all)) write_csv(all[[nm]],file.path(out,'anuais',nm,paste0(year,'.csv')))
  invisible(TRUE)
}
