# Auditoria dos arquivos de referência

Fontes efetivamente inspecionadas neste trabalho:

| ZIP | Escopo observado | Ajuste necessário |
|---|---|---|
| `R(2).zip` | 14 módulos: configuração, Parquet, deflatores, decomposição de Theil, mapas, visualizações, indicadores | Código histórico misturava a seleção automática de visitas, reconstruía zeros estruturais e utilizava configuração de inferência não documentada nas figuras |
| `replicacao_paper.zip` | 21 scripts R com fases de leitura, decomposição, validação, gráficos e relatório | Inferência principal por 200 pesos bootstrap, `mse=TRUE`, escala `1/199`; visita A1 em 2022; classificação racial `1+3, 2+4, 5` |
| `Graficos_Capitulo_R_Stata_Com_Dados.zip` | Script R de gráficos com `ggthemes::theme_stata()` e 22 CSVs agregados | Gráficos apenas LEEM CSVs agregados; não reestimam microdados nem verificam Taylor |
| `TCC_Autonomia_Intro_Ref_Methods(6).pdf` | Metodologia, pp. impressas 27–32 | Texto contém erro de digitação (A5 em 2022); decisão do autor: A1 em 2022, A5 em 2020–2021. A partição racial em 3 grupos foi definida posteriormente. Taylor como aproximação do desenho amostral. |

**Atenção:** não havia dois ZIPs de scripts R no último envio deste chat: `dados_utilizados.zip` contém 22 CSVs, e `Capitulo_Analise_PNAD_LaTeX_e_Dados(1).zip` contém predominantemente CSVs, PDFs e scripts Python. Os ZIPs R inspecionados foram recuperados do histórico do próprio projeto e identificados pelo nome. Caso outros dois ZIPs sejam os desejados, a revisão comparativa das implementações originais deve ser atualizada.

**Decisões posteriores do autor prevalecem sobre o texto desatualizado:** A1 em 2022 e agregação `1+3 | 2+4 | 5` em todos os resultados. A versão anterior deste repositório havia inadvertidamente alterado ambas; esta revisão corrige isso.

A auditoria identifica divergências de configuração e metodologia, mas NÃO declara que os scripts antigos geraram estatísticas incorretas em todos os cenários. Para comprovar divergências numéricas é indispensável reexecutar as duas especificações com os Parquets e confrontar seus universos.
