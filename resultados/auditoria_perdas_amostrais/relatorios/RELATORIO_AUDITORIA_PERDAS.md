# Auditoria quantitativa das perdas amostrais — PNAD Contínua 2012–2025

Monografia *Anatomia da Desigualdade Brasileira* — decomposição racial de Theil T e L.
Gerado automaticamente por `scripts/auditoria_perdas_amostrais.R` em 2026-11-22 19:05.

## 1. Objetivo e escopo

Auditoria exclusivamente descritiva do fluxo de seleção amostral: identificar e mensurar, por ano, universo e conceito de rendimento, quantas observações são perdidas em cada etapa da construção dos conceitos e dos critérios de elegibilidade. Nenhuma regra metodológica foi alterada; nenhum resultado oficial foi modificado. Os critérios auditados são os efetivamente implementados em `PNAD_Taylor_Repo/R/` (`01_load_data.R`, `02_prepare.R`, `04_process.R`, `03_theil_taylor.R`); os Parquets são apenas lidos.

Universos: **A (figuras)** — 25–64 anos na força de trabalho; **B (monografia)** — trabalho 14+ (ETP/ETT/ETF), moradores elegíveis de todas as idades (EDTPC/HTRPC). A ETRPC **não é estimada** no perfil monografia (`concepts()` em `04_process.R`), portanto não é auditada no universo B.

## 2. Fontes e estados originais dos rendimentos

Parquets anuais `Data/Anual/Parquet Files/PNADC_<ano>_A<visita>.parquet` (A1 em 2012–2019 e 2022–2025; A5 em 2020–2021), gerados por `R/pipeline_desigualdade_novo_v1/03_importar_input_parquet.R`: cada valor originalmente igual a zero recebeu `flag_zero_original_<V>` = TRUE antes da recodificação zero→NA (`renda_limpa`). A auditoria reconstrói o estado original por linha: positivo atual ⇒ originalmente positivo; NA + flag TRUE ⇒ **zero original**; NA + flag FALSE ⇒ **ausente original**. Não há negativos nem não finitos nos Parquets atuais (`zeros_<ano>.csv`, `negativos_no_parquet = 0`); as variáveis VD* de rendimento do IBGE não admitem negativos por construção. Os zeros originais são conferidos, por variável, contra `PNAD_Taylor_Repo/outputs/auditoria/zeros_<ano>.csv`.

O arquivo `resumo_todas_decomposicoes.csv` citado no escopo **não existe** na árvore do projeto; os resultados utilizados pela monografia estão em `PNAD_Taylor_Repo/outputs/tabelas/decomposicoes_<ano>.csv` e `decomposicoes_todos_anos.csv`, usados como referência de reconciliação.

## 3. Etapas auditadas (atribuição sequencial)

- **E0** base anual (todas as pessoas do Parquet).
- **E1** estrutural: leitura estrita do pipeline (`read_year`) — peso positivo, UPA/Estrato presentes, chave individual única, quatro trimestres; violações **interrompem** a execução (asserts), não há exclusões silenciosas (E1 = E0).
- **E2** demográfica: faixa etária do universo e, nos conceitos domiciliares, elegibilidade V2005 ∈ 1:16 (morador elegível).
- **E3** força de trabalho (VD4001 = 1) — somente universo A.
- **E4** classificação racial válida (V2010: 1+3 Brancos, 2+4 Negros, 5 Indígenas; demais códigos/ausentes = sem raça válida, nunca redistribuídos).
- **E5** disponibilidade do rendimento (ETP/ETT/ETF/EDTPC): positivo e finito, com subcausas por estado original; conceitos construídos (ETRPC/HTRPC) passam direto à etapa domiciliar.
- **E6** construção domiciliar (ETRPC base ETT; HTRPC base habitual), causa dominante por prioridade: idade inválida de algum elegível > ausência de adulto 14+ > adulto elegível sem rendimento positivo observado.
- **E7** residual (esperado zero); **E8** amostra final — deve reproduzir o `n` do pipeline e, em 2025 (universo A), a Tabela 4.2 da monografia.

Convenções documentadas: o pipeline testa raça e renda simultaneamente; a ordem sequencial raça→renda desta auditoria não altera totais, apenas a atribuição. Domicílios: regra exata do `prepare_year` (menores de 14 entram no denominador, sem renda zero imputada; falta de idade ou de renda de qualquer adulto elegível invalida o domicílio inteiro).

## 4. Resultados — 2025, universo A (Tabela 4.2)

| Conceito | Base | Demografica | Forca | Raca | Renda | Domiciliar | Final | Retencao_pct |
|------|------|------|------|------|------|------|------|-|
| ETP | 408.364 | 220.959 | 159.457 | 159.427 | 146.768 | 146.768 | 146.768 | 35,9 |
| ETT | 408.364 | 220.959 | 159.457 | 159.427 | 146.947 | 146.947 | 146.947 | 36,0 |
| ETF | 408.364 | 220.959 | 159.457 | 159.427 | 151.388 | 151.388 | 151.388 | 37,1 |
| ETRPC | 408.364 | 220.869 | 159.374 | 159.344 | 159.344 | 75.282 | 75.282 | 18,4 |
| EDTPC | 408.364 | 220.869 | 159.374 | 159.344 | 158.168 | 158.168 | 158.168 | 38,7 |

### 4.1 Estados originais entre os potencialmente elegíveis

| Conceito | Potencialmente_elegiveis | Zero_original | Pct_zero | Ausente_original | Pct_ausente | Negativo_ou_infinito |
|------|------|------|------|------|------|-|
| ETP | 159.457 | 3.708 | 2,3 | 8.954 | 5,6 | 0 |
| ETT | 159.457 | 3.554 | 2,2 | 8.929 | 5,6 | 0 |
| ETF | 159.457 | 2.450 | 1,5 | 5.592 | 3,5 | 0 |
| ETRPC | 159.374 | 0 | 0,0 | 0 | 0,0 | 0 |
| EDTPC | 159.374 | 1.176 | 0,7 | 0 | 0,0 | 0 |

### 4.2 Validação contra as contagens publicadas

| Conceito | Tabela_4_2 | Reproduzido | Pipeline | Status |
|------|------|------|------|-|
| ETP | 146.768 | 146.768 | 146.768 | identico |
| ETT | 146.947 | 146.947 | 146.947 | identico |
| ETF | 151.388 | 151.388 | 151.388 | identico |
| ETRPC | 75.282 | 75.282 | 75.282 | identico |
| EDTPC | 158.168 | 158.168 | 158.168 | identico |

### 4.3 Interpretação (descritiva)

Em 2025 (universo A), a retencao final sobre a base anual varia de 18,4% (ETRPC) a 38,7% (EDTPC). Entre os potencialmente elegiveis, a maior perda de ETP/ETT e de rendimentos originalmente ausentes, seguida dos zeros originais recodificados para NA; na ETRPC, a causa dominante e a invalidacao domiciliar: 102.097 domicilios com moradores elegiveis foram invalidados (102.097 por adulto elegivel sem rendimento positivo observado), afetando 293.682 pessoas elegiveis, ao passo que 114.561 pessoas elegiveis pertencem a domicilios validos. As diferencas entre conceitos refletem as regras de elegibilidade e de construcao documentadas; interpretacao descritiva, sem atribuicao causal.

## 6. Diagnóstico domiciliar — ETRPC × HTRPC (2025)

| Conceito | Medida | Valor |
|------|------|-|
| ETRPC | domicilios_com_morador_elegivel | 152.488 |
| ETRPC | com_idade_valida | 152.488 |
| ETRPC | com_adulto_14_mais | 152.488 |
| ETRPC | validos_construcao | 50.391 |
| ETRPC | invalidados_total | 102.097 |
| ETRPC | invalidados_idade | 0 |
| ETRPC | invalidados_sem_adulto | 0 |
| ETRPC | invalidados_adulto_sem_renda | 102.097 |
| ETRPC | pessoas_elegiveis_em_domicilios_validos | 114.561 |
| ETRPC | pessoas_elegiveis_em_domicilios_invalidos | 293.682 |
| ETRPC | pessoas_afetadas_causa_idade | 0 |
| ETRPC | pessoas_afetadas_causa_sem_adulto | 0 |
| ETRPC | pessoas_afetadas_causa_adulto_sem_renda | 293.682 |
| ETRPC | adultos_sem_renda_zero_original | 4.852 |
| ETRPC | adultos_sem_renda_ausente_original | 152.758 |
| HTRPC | domicilios_com_morador_elegivel | 152.488 |
| HTRPC | com_idade_valida | 152.488 |
| HTRPC | com_adulto_14_mais | 152.488 |
| HTRPC | validos_construcao | 52.251 |
| HTRPC | invalidados_total | 100.237 |
| HTRPC | invalidados_idade | 0 |
| HTRPC | invalidados_sem_adulto | 0 |
| HTRPC | invalidados_adulto_sem_renda | 100.237 |
| HTRPC | pessoas_elegiveis_em_domicilios_validos | 119.087 |
| HTRPC | pessoas_elegiveis_em_domicilios_invalidos | 289.156 |
| HTRPC | pessoas_afetadas_causa_idade | 0 |
| HTRPC | pessoas_afetadas_causa_sem_adulto | 0 |
| HTRPC | pessoas_afetadas_causa_adulto_sem_renda | 289.156 |
| HTRPC | adultos_sem_renda_zero_original | 0 |
| HTRPC | adultos_sem_renda_ausente_original | 152.758 |

### 6.1 Explicação quantitativa da diferença ETRPC × EDTPC

A ETRPC exige que **todos** os adultos elegíveis (14+) tenham ETT positivo observado — qualquer adulto sem rendimento observado invalida o domicílio inteiro —, enquanto a EDTPC usa o rendimento domiciliar per capita de todas as fontes (VD5002) produzido pelo IBGE. As causas estão quantificadas em `csv/auditoria_domiciliar_2025.csv`, com subcausas de adultos sem rendimento por estado original (zero/ausente), e a composição por número de adultos em `csv/distribuicao_adultos_domicilios_2025.csv`.

## 5. Série temporal 2012–2025 — universo A

| ano | EDTPC | ETF | ETP | ETRPC | ETT |
|------|------|------|------|------|-|
| 2012 | 159.815 | 149.508 | 143.752 | 58.247 | 143.958 |
| 2013 | 166.737 | 156.325 | 150.162 | 62.158 | 150.348 |
| 2014 | 170.356 | 159.982 | 153.934 | 63.095 | 154.134 |
| 2015 | 169.905 | 158.348 | 151.819 | 62.569 | 152.026 |
| 2016 | 170.848 | 157.493 | 150.840 | 62.411 | 151.018 |
| 2017 | 169.624 | 154.763 | 147.725 | 62.103 | 147.938 |
| 2018 | 167.877 | 153.376 | 146.572 | 63.032 | 146.811 |
| 2019 | 166.552 | 152.676 | 145.861 | 64.023 | 146.113 |
| 2020 | 127.624 | 117.974 | 109.321 | 45.025 | 109.448 |
| 2021 | 122.438 | 112.208 | 105.998 | 43.482 | 106.081 |
| 2022 | 140.916 | 132.199 | 127.093 | 58.280 | 127.249 |
| 2023 | 143.516 | 135.469 | 130.397 | 62.857 | 130.548 |
| 2024 | 145.609 | 138.541 | 133.861 | 66.044 | 134.022 |
| 2025 | 158.168 | 151.388 | 146.768 | 75.282 | 146.947 |

Retenção (% da base anual):

| ano | EDTPC | ETF | ETP | ETRPC | ETT |
|------|------|------|------|------|-|
| 2012 | 35,8 | 33,5 | 32,2 | 13,0 | 32,2 |
| 2013 | 36,2 | 33,9 | 32,6 | 13,5 | 32,6 |
| 2014 | 36,6 | 34,4 | 33,1 | 13,6 | 33,1 |
| 2015 | 37,0 | 34,5 | 33,1 | 13,6 | 33,1 |
| 2016 | 37,2 | 34,3 | 32,8 | 13,6 | 32,9 |
| 2017 | 37,0 | 33,8 | 32,3 | 13,6 | 32,3 |
| 2018 | 37,1 | 33,9 | 32,4 | 13,9 | 32,4 |
| 2019 | 37,5 | 34,4 | 32,9 | 14,4 | 32,9 |
| 2020 | 35,9 | 33,2 | 30,8 | 12,7 | 30,8 |
| 2021 | 36,5 | 33,5 | 31,6 | 13,0 | 31,7 |
| 2022 | 37,4 | 35,1 | 33,7 | 15,5 | 33,8 |
| 2023 | 37,5 | 35,4 | 34,0 | 16,4 | 34,1 |
| 2024 | 38,1 | 36,3 | 35,1 | 17,3 | 35,1 |
| 2025 | 38,7 | 37,1 | 35,9 | 18,4 | 36,0 |

Contagens por ano, etapas completas, universo B e populações expandidas: `csv/fluxo_amostral_2012_2025.csv`. Mudanças entre anos (inclusive 2020–2021, visita A5, e 2022) são **diferenças descritivas**; a auditoria não faz atribuição causal.

## 7. Testes automáticos de consistência

Verificações executadas: **650**; falhas: **0**. Detalhe em `csv/testes_consistencia.csv`. Cobrem: identidade do fluxo (E0 − exclusões = final); rendimento final estritamente positivo; paridade dos zeros originais com `zeros_<ano>.csv`; reconstrução domiciliar idêntica ao pipeline (valores e padrão de NA, tolerância 1e-10); `n` final igual ao de `decomposicoes_<ano>.csv` (ambos os perfis, todos os anos); reprodução da Tabela 4.2 (2025, universo A); chave individual sem duplicações; recortes raciais somando o total.

Todas as verificações foram aprovadas.

## 8. Limitações

- Estados originais dependem das `flag_zero_original_*` (completude confirmada em `zeros_<ano>.csv`, `flag_original_completa = TRUE`). Hipotéticos negativos originais seriam indistinguíveis de ausências originais; VD* não admitem negativos e `negativos_no_parquet = 0` em todos os anos.
- ETRPC inexistente no perfil monografia: nenhuma contagem B/ETRPC é produzida.
- Percentuais ponderados usam V1032 (pessoa); denominadores explícitos: base anual (`pop_e0`) e amostra final (`pop_final`) por combinação.
- Recortes com n < 30 estão sinalizados (`aviso_baixa_cobertura`), sem supressão de valores.
- A atribuição sequencial é convenção da auditoria (raça antes de renda; no universo A domiciliar, faixa antes de elegibilidade); totais não dependem dela.

## 9. Arquivos produzidos

- `csv/fluxo_amostral_2012_2025.csv` — contagens, exclusões, subcausas, populações expandidas, retenção e `n_oficial_pipeline`, por ano × universo × conceito (formato largo, etapas em colunas).
- `csv/classificacao_rendimentos_2012_2025.csv` — estados originais por escopo (base total e potencialmente elegíveis).
- `csv/exclusoes_multiplos_motivos.csv` — condições independentes sobrepostas (não somáveis).
- `csv/auditoria_domiciliar_2025.csv`, `csv/distribuicao_adultos_domicilios_2025.csv`.
- `csv/comparacao_tabela_4_2.csv`, `csv/resumo_perdas_2025.csv`, `csv/amostra_final_recortes_2025.csv` (raça, sexo, UF).
- `csv/testes_consistencia.csv`, `csv/fontes_utilizadas.csv` (Parquet, bytes, md5, visita por ano).
- `relatorios/RELATORIO_AUDITORIA_PERDAS.md`, `latex/TABELAS_APENDICE_B.tex`.
- Intermediários por ano em `csv/partes/`; logs de sessão em `logs/`.

## 10. Preservação e reprodutibilidade

Execução: `Rscript scripts/auditoria_perdas_amostrais.R [anos|relatorios]`. Grava exclusivamente em `outputs/auditoria_perdas_amostrais/`. **Nenhum** script da pasta `R/` do projeto ou do pacote modular, Parquet, tabela, gráfico ou resultado oficial foi alterado; os microdados são apenas lidos pelo mesmo `read_year()` do pipeline. Pacotes: `data.table`, `arrow`, `readxl`.

