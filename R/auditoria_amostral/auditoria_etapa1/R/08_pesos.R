# Comparacao registro a registro com microdados da mesma visita obtidos do IBGE.
# Data de modificacao e MD5 local sao evidencias de proveniencia, nao de reponderacao.
key_normalize <- function(d,keys) {
  for(k in keys) {
    x <- trimws(as.character(d[[k]]))
    assert(!anyNA(x) && all(grepl('^[0-9]+$',x)),paste('Chave invalida:',k))
    set(d,j=k,value=sub('^0+(?=[0-9])','',x,perl=TRUE))
  }
  assert(!anyDuplicated(d,by=keys),'Chave de pessoa duplicada na verificacao de pesos.')
  d
}
verify_weights <- function(raw,year,cfg,out,enabled=TRUE) {
  visit <- unname(cfg$visits[as.character(year)])
  source <- attr(raw,'source_info')
  base <- data.table(ano=year,visita=visit,arquivo=source$arquivo,md5=source$md5,
       bytes=source$bytes,n_local=nrow(raw),pop_local=sum(as.numeric(raw[[cfg$weight]])),
       status='inconclusivo',mensagem='',n_oficial=NA_integer_,n_pareados=NA_integer_,
       n_local_sem_par=NA_integer_,n_oficial_sem_par=NA_integer_,n_pesos_diferentes=NA_integer_,
       max_diferenca_abs=NA_real_,pop_oficial=NA_real_,data_consulta=as.character(Sys.time()))
  loc <- copy(raw[,c(keys_pessoa,cfg$weight),with=FALSE]); setnames(loc,cfg$weight,'peso_local')
  local_uf <- loc[,.(n_local=.N,pop_local=sum(as.numeric(peso_local))),by=UF]
  local_uf[,ano:=year]
  if(!enabled || !requireNamespace('PNADcIBGE',quietly=TRUE)) {
    base[,mensagem:=if(!enabled) 'Download desabilitado; versao nao comprovada' else 'PNADcIBGE ausente; versao nao comprovada']
    return(list(resumo=base,uf=local_uf))
  }
  tryCatch({
    cache <- file.path(out,'referencia_ibge',paste0(year,'_A',visit)); dir.create(cache,recursive=TRUE,showWarnings=FALSE)
    assert(length(list.files(cache,all.files=FALSE))==0L,'Pasta de referencia nao vazia; use uma nova execucao.')
    ref <- as.data.table(PNADcIBGE::get_pnadc(year=year,interview=visit,selected=FALSE,
           vars=unique(c(keys_pessoa,cfg$weight,'V1016')),labels=FALSE,deflator=FALSE,design=FALSE,
           reload=TRUE,savedir=cache))
    assert_columns(ref,c(keys_pessoa,cfg$weight,'V1016'),'Referencia IBGE')
    assert(nrow(ref)>0 && all(as.integer(ref$Ano)==year) && all(as.integer(ref$V1016)==visit),'Ano/visita oficial divergente.')
    ref <- ref[,c(keys_pessoa,cfg$weight),with=FALSE]; setnames(ref,cfg$weight,'peso_oficial')
    loc <- key_normalize(loc,keys_pessoa); ref <- key_normalize(ref,keys_pessoa)
    loc[,peso_local:=as.numeric(peso_local)]; ref[,peso_oficial:=as.numeric(peso_oficial)]
    assert(all(all_positive(ref$peso_oficial)),'Peso oficial invalido.')
    join <- merge(loc,ref,by=keys_pessoa,all=TRUE,sort=FALSE)
    join[,pareado:=!is.na(peso_local)&!is.na(peso_oficial)]
    join[,dif:=peso_local-peso_oficial]
    # tolerancia para armazenamento numerico; divergencias nao significam automaticamente peso antigo.
    join[,diverge:=pareado & abs(dif) > (1e-7 + 1e-10*abs(peso_oficial))]
    nmatch <- sum(join$pareado); ndiff <- sum(join$diverge,na.rm=TRUE)
    base[,`:=`(n_oficial=nrow(ref),n_pareados=nmatch,n_local_sem_par=nrow(loc)-nmatch,
          n_oficial_sem_par=nrow(ref)-nmatch,n_pesos_diferentes=ndiff,
          max_diferenca_abs=if(nmatch) max(abs(join$dif[join$pareado])) else NA_real_,pop_oficial=sum(ref$peso_oficial))]
    ok <- nmatch==nrow(loc) && nmatch==nrow(ref) && ndiff==0L
    base[,`:=`(status=if(ok) 'coincide_referencia_IBGE_atual' else 'divergencia_referencia_IBGE',
         mensagem=if(ok) 'Chaves e V1032 coincidem com a referencia obtida nesta execucao.' else 'Investigar versao, chaves ou conversao; nao prova uso de peso antigo.')]
    uf <- join[,.(n_local=sum(!is.na(peso_local)),n_oficial=sum(!is.na(peso_oficial)),n_pareados=sum(pareado),
             n_divergentes=sum(diverge,na.rm=TRUE),pop_local=sum(peso_local,na.rm=TRUE),pop_oficial=sum(peso_oficial,na.rm=TRUE)),by=UF]
    uf[,`:=`(ano=year,dif_pop_pct=pct(pop_local-pop_oficial,pop_oficial))]
    files <- list.files(cache,recursive=TRUE,full.names=TRUE); files <- files[!file.info(files)$isdir]
    if(length(files)) write_csv(rbindlist(lapply(files,metadata_file)),file.path(out,'proveniencia',paste0('referencia_ibge_',year,'.csv')))
    list(resumo=base,uf=uf)
  },error=function(e) {base[,`:=`(status='inconclusivo',mensagem=conditionMessage(e))]; list(resumo=base,uf=local_uf)})
}
