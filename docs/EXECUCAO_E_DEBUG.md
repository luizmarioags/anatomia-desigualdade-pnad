# Roteiro recomendado de execução e depuração

1. Inicie pelo piloto `Rscript run.R 2025`. Essa operação NÃO cria 2012–2024 nem os gráficos que dependem dos 14 anos; o aviso é esperado.
2. Se ocorrer `Parquet obrigatorio nao encontrado`, confirme a visita: **A5 somente em 2020 e 2021; A1 em 2022 e nos demais anos**. O texto anterior com A5 para 2022 continha erro de digitação. Não há substituição automática de visitas.
3. Se ocorrer `variaveis ausentes`, verifique o dicionário original daquela visita/ano. Não renomeie variáveis de fontes diferentes para fazer o pipeline passar.
4. Se ocorrer `Deflator faltante`, inspecione `ano/trimestre/UF` e nomes `CO2`/`CO2e`. O código interrompe em vez de supor fator igual a 1.
5. Se ocorrer `EP_nao_identificavel`, examine n, UPAs, estratos e `survey.lonely.psu`. O ponto não é descartado; o erro-padrão fica NA e o aviso é salvo. Não substitua manualmente o EP por zero.
6. Em `outputs/auditoria/zeros_ANO.csv`, verifique `zero_no_parquet`, `zero_original_flag` e `flag_original_completa`. Se a origem já substituiu zeros por NA e NÃO preservou os indicadores, não é possível recuperar a contagem original sem o parquet bruto. A coluna avisa disso.
7. Confira `cobertura_ANO.csv`: baixa cobertura de ETRPC/HTRPC pode refletir ausência de renda de adultos e a decisão de não imputar zeros.
8. Os gráficos PDF/PNG/SVG são salvos em pastas de extensão; os mapas só são gerados se uma malha `sf` de UFs estiver disponível.
9. Confira a soma das parcelas, `n_grupos`, `grupos_presentes`, `n_efetivo_Kish`, `status_EP` e `avisos` nas tabelas antes da redação.
10. Ao encerrar, rode com `Rscript run.R` sem ano para processar de 2012 a 2025; este programa não cria checkpoints nem apaga outras pastas dos microdados.

Observação: o repositório tem testes autônomos do motor e gradientes; os testes matemáticos foram checados separadamente, mas testes e microdados NÃO puderam ser executados neste ambiente sem R e sem a rede institucional.
