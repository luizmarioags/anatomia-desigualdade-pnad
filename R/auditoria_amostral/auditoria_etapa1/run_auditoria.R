# Execute este arquivo depois de EXTRAIR o ZIP. Nao execute o ZIP com source().
# No RStudio: source(file.choose(), encoding='UTF-8') e selecione run_auditoria.R.
(function() {
  args <- commandArgs(trailingOnly=FALSE)
  f <- grep('^--file=',args,value=TRUE)
  # source() pode ter varios frames; encontrar o ofile que aponta para este script.
  fs <- unlist(lapply(sys.frames(),function(x) if(exists('ofile',x,inherits=FALSE)) as.character(get('ofile',x,inherits=FALSE)) else NULL))
  fs <- fs[basename(fs)=='run_auditoria.R']
  script <- if(length(fs)) tail(fs,1) else if(length(f)) sub('^--file=','',f[1]) else 'run_auditoria.R'
  root <- dirname(normalizePath(script,winslash='/',mustWork=TRUE))
  source(file.path(root,'00_config.R'),local=TRUE,encoding='UTF-8')
  library(data.table)
  for(v in c('arrow','survey','ggplot2')) if(!requireNamespace(v,quietly=TRUE)) stop('Instale o pacote: ',v)
  for(f in sort(list.files(file.path(root,'R'),pattern='[.]R$',full.names=TRUE))) source(f,local=TRUE,encoding='UTF-8')
  assert(length(years)>0&&all(years%in%2012:2025)&&!anyDuplicated(years),'Anos invalidos.')
  if(!nzchar(data_dir)) {
    # Descoberta automatica: layouts deste repositorio publico e da arvore
    # original do projeto (Data/Anual/... ou dados/parquet_files). Ordem inalterada
    # alem da inclusao dos subdiretorios de Parquets.
    candidates <- unique(c(file.path(project_root,'dados','parquet_files'),file.path(project_root,'Data','Anual','Parquet Files'),file.path(project_root,'data'),file.path(project_root,'dados'),project_root,dirname(project_root),file.path(dirname(project_root),'data'),file.path(dirname(project_root),'dados')))
    sample <- sprintf('PNADC_%d_A%d.parquet',years[1],visits[as.character(years[1])])
    found <- candidates[file.exists(file.path(candidates,sample))]
    if(length(found)>=1L) data_dir <- found[1] else if(interactive()) {
      message('Selecione um dos Parquets originais PNADC_YYYY_A1/A5.parquet:'); data_dir <- dirname(file.choose())
    } else stop('Defina data_dir em 00_config.R (ou a variavel PNAD_DATA_DIR).')
  }
  if(!nzchar(deflator_file)) {
    cand_def <- unique(c(file.path(project_root,'dados','docs','deflator_PNADC_2025.xls'),file.path(project_root,'Data','Anual','Docs','deflator_PNADC_2025.xls')))
    cand_def <- cand_def[file.exists(cand_def)]
    if(length(cand_def)>=1L) deflator_file <- cand_def[1] else if(interactive()) {
      message('Selecione o MESMO arquivo de deflatores CO2/CO2e usado na monografia:'); deflator_file <- file.choose()
    } else stop('Defina deflator_file em 00_config.R (ou a variavel PNAD_DEFLATOR_FILE).')
  }
  assert(dir.exists(data_dir)&&file.exists(deflator_file),'Caminhos inexistentes.')
  # O loader original espera data_root + caminho relativo do deflator.
  # Carregamos o deflator com cfg temporario para aceitar outro diretorio.
  cfg <- list(data_root=normalizePath(data_dir,winslash='/'),data_subdir='',visits=visits,
              weight='V1032',psu='UPA',stratification='Estrato',lonely_psu=lonely_psu,profiles=c('figuras','monografia'))
  dcfg <- cfg; dcfg$data_root <- dirname(normalizePath(deflator_file,winslash='/')); dcfg$deflator_relative <- basename(deflator_file)
  def <- load_deflators(dcfg)
  for(y in years) assert(file.exists(parquet_path(cfg,y)),paste('Arquivo obrigatorio ausente:',parquet_path(cfg,y)))
  if(!nzchar(output_dir)) output_dir <- file.path(if(dir.exists(project_root)) project_root else root,'outputs','auditoria_etapa1')
  out <- file.path(output_dir,paste0(format(Sys.time(),'%Y%m%d_%H%M%S'),'_',Sys.getpid()))
  assert(!dir.exists(out),'Diretorio de execucao ja existe.')
  dir.create(out,recursive=TRUE,showWarnings=FALSE)
  write_csv(attr(def,'proveniencia'),file.path(out,'proveniencia','deflator.csv'))
  write_csv(data.table(ano=years,visita_projeto=unname(visits[as.character(years)]),visita_IBGE_rendimento=ifelse(years%in%2020:2022,5L,1L)),file.path(out,'tabelas','visitas.csv'))
  writeLines(c('As mudanças de visita na série construída neste trabalho ocorreram em 2020 e 2022. Utilizou-se a primeira visita entre 2012 e 2019, a quinta em 2020 e 2021 e a primeira entre 2022 e 2025. A divulgação oficial de rendimentos de todas as fontes do IBGE utiliza a quinta visita também em 2022. As alterações nas condições de coleta durante a pandemia e as diferenças de visita recomendam cautela na interpretação temporal.'),file.path(out,'correcao_pagina_30.txt'),useBytes=TRUE)
  writeLines(capture.output(sessionInfo()),file.path(out,'sessionInfo.txt'))
  file.copy(file.path(root,'00_config.R'),file.path(out,'config_utilizada.R'))
  writeLines(c(paste('data_dir:',cfg$data_root),paste('deflator:',deflator_file),paste('lonely_psu:',cfg$lonely_psu),paste('verificar pesos:',verify_official)),file.path(out,'config_resolvida.txt'))
  old <- options(survey.lonely.psu=cfg$lonely_psu,survey.adjust.domain.lonely=FALSE); on.exit(options(old),add=TRUE)
  message('Saidas: ',out)
  status <- list()
  for(y in years) {
    ok <- tryCatch({run_audit_year(y,cfg,def,out); TRUE},error=function(e){message('FALHA ',y,': ',conditionMessage(e)); conditionMessage(e)})
    status[[length(status)+1L]] <- data.table(ano=y,status=if(isTRUE(ok)) 'concluido' else 'falhou',mensagem=if(isTRUE(ok)) '' else as.character(ok))
    write_csv(rbindlist(status),file.path(out,'status_execucao.csv')); gc()
  }
  st <- rbindlist(status); done <- st[status=='concluido',ano]
  assert(length(done)>0,paste('Nenhum ano concluido; ver',out))
  x <- consolidate(out,done)
  tryCatch(make_outputs(x,out),error=function(e){writeLines(conditionMessage(e),file.path(out,'erro_graficos.txt')); warning('Tabelas preservadas; falha em graficos: ',conditionMessage(e))})
  if(length(done)!=length(years)) warning('Execucao parcial: verificar status_execucao.csv antes de interpretar.')
  message('Auditoria encerrada. Consulte: ',out)
})()
