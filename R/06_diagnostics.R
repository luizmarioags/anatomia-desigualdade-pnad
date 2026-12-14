# ETAPA 6: auditoria explicita dos erros-padrao de Taylor e da cobertura.
# Nunca converter NA em EP zero: EP indisponivel significa incerteza nao estimada.
make_ci_diagnostics <- function(results, cfg, out) {
  # copy() impede que := altere o objeto results recebido do pipeline.
  d <- data.table::copy(data.table::as.data.table(results))
  if (!nrow(d)) return(invisible(NULL))
  d[, ep_ok := is.finite(EP) & EP >= 0 & is.finite(IC95_inf) & is.finite(IC95_sup)]
  s <- d[, .(n_estatisticas=.N,
             ep_disponivel=sum(ep_ok),
             ep_ausente=sum(!ep_ok),
             taxa_ep_disponivel_pct=round(100*mean(ep_ok), 2)),
           by=.(ano,perfil,renda,dominio,tipo,indicador)]
  # Nao usar d[!ep_ok, ...] nesta versao do data.table: em certos
  # caminhos de avaliacao, o nome isolado e buscado fora da tabela.
  # Comparacao explicita garante que a coluna e avaliada corretamente.
  ausentes <- d[ep_ok == FALSE, .(ano,perfil,renda,dominio,painel,tipo,indicador,
                           valor,EP,n,n_UPAs,n_efetivo_Kish,status_EP,avisos)]
  write_csv(s, file.path(out,"auditoria","diagnostico_ep_resumo.csv"))
  write_csv(ausentes, file.path(out,"auditoria","diagnostico_ep_ausente.csv"))
  if (nrow(ausentes)) {
    log_info("ATENCAO: ",nrow(ausentes)," de ",nrow(d),
             " estimativas possuem EP/IC95% indisponivel. Ver auditoria/diagnostico_ep_ausente.csv")
  }
  wanted <- d[perfil=="figuras" & ano==2025 & dominio=="Brasil" & renda=="ETT" &
              indicador=="parcela_dentro_pct" & tipo=="T"]
  if (nrow(wanted)==1L && !wanted$ep_ok[1L]) {
    log_info("CRITICO: IC de ETT/Brasil/2025 nao identificado. Ver campo avisos no CSV.",
             " Configuracao survey.lonely.psu=",cfg$lonely_psu,
             ". Nao apresentar figuras sem aviso e NAO imputar EP.")
  }
  invisible(s)
}
