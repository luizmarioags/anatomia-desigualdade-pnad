# Anatomia da Desigualdade Brasileira — PNAD Contínua 2012–2025

Código e resultados da monografia **"Anatomia da Desigualdade Brasileira"**
(Luiz Mario Andrade Gomes da Silva; orientador Carlos Alberto Ramos; UnB/FACE,
Departamento de Economia, 2026), que adapta ao Brasil a abordagem de
**Galor & Wainstock (2025, NBER w34558)** decompondo a desigualdade de renda —
medida pelos índices de **Theil T e Theil L** — em componentes **entre** e
**dentro** de grupos raciais, com inferência por **linearização de Taylor** que
respeita o desenho amostral complexo da PNAD Contínua (estratos, UPAs e pesos).

> **Resultado central (2025, pessoas de 25–64 anos na força de trabalho, renda
> efetiva de todos os trabalhos estritamente positiva):** 93,38% do Theil T é
> desigualdade **dentro** dos grupos raciais (IC95%: 92,73–94,02), enquanto o
> rendimento médio dos negros é 40,66% inferior ao dos brancos.

O repositório é integralmente **descritivo**: nenhuma interpretação causal é
atribuída aos componentes da decomposição.

## Estrutura

```
anatomia-desigualdade-pnad/
├── construir_bases.R          # Etapa 1: ZIP oficial -> TXT -> Parquet nominal (+ auditorias)
├── run.R                      # Etapa 2-4: tratamento, Theil T/L, Taylor, tabelas e figuras
├── parcelas_intragrupo.R      # Figuras f10: parcela do componente "dentro" por grupo racial
├── replot.R                   # Regera figuras a partir dos CSVs (sem reprocessar Parquets)
├── run_sensibilidade_lonely.R # Sensibilidade adjust x average (estratos com UPA unica)
├── audit_rendas_2025.R        # Auditoria isolada ETRPC/EDTPC/HTRPC (bug V2005)
├── diagnostico_rapido.R       # Diagnostico de EPs ausentes a partir dos CSVs
├── diagnostico_desenho_2025.R # UPAs por estrato e comparacao de variancia (2025)
├── instalar_pacotes.R         # Dependencias explicitas (nada instala sozinho)
├── baixar_microdados.R        # Download opcional dos 14 ZIPs do FTP do IBGE
├── config/config.R            # UNICA configuracao de execucao
├── R/                         # Motor: 00_utility ... 06_diagnostics
│   ├── construir_bases/       # Modulos da Etapa 1 (fontes, ZIP->TXT, Parquet, auditoria)
│   └── auditoria_amostral/    # Auditoria amostral (pacote auditoria_etapa1 + perdas)
├── tests/                     # Testes sinteticos e de integridade (R e um em Python)
├── docs/                      # Decisoes metodologicas, formulas de Taylor, auditorias
├── dados/                     # Deflator + inputs + dicionarios (versionados); ZIPs/TXT/Parquets (nao versionados)
├── resultados/                # Snapshot congelado dos resultados usados na monografia
└── outputs/                   # (gerado) saidas de novas execucoes — nao versionado
```

## Metodologia (como no capítulo 3 da monografia)

Fonte: microdados **anuais por visita** da PNAD Contínua (IBGE), 14 cortes
anuais. Políticas **fixas**, sem exceções:

- **Visitas** — A1 em 2012–2019 e 2022–2025; **A5** em 2020–2021. Nenhuma busca
  por visitas alternativas. (A opção por A1 em 2022 é decisão do estudo; a
  divulgação oficial de rendimentos usou A5 nesse ano.)
- **Cinco conceitos de rendimento efetivo** — `ETP=VD4017` (trabalho principal),
  `ETT=VD4020` (todos os trabalhos), `ETF=VD4022` (todas as fontes),
  `ETRPC` = soma estrita de ETT dos moradores elegíveis de 14+ com renda
  observada, dividida por **todos** os moradores elegíveis (V2005 1–16; menores
  só no denominador; renda ausente de qualquer adulto trava o domicílio em NA),  e `EDTPC=VD5002` (domiciliar per capita oficial de todas as fontes).
  No perfil ampliado usa-se também `HTRPC` (equivalente **habitual**, VD4019).
- **Zeros e negativos → NA** — toda variável monetária em R$ (confirmada no
  dicionário oficial) originalmente zero, negativa ou não finita é recodificada
  para NA, com flag `flag_zero_original_*` e auditoria por recorte. **Nada é
  imputado como zero** e nenhuma soma estrita usa `na.rm=TRUE`. Todos os
  cálculos usam rendas **estritamente positivas** com cor/raça válida.
- **Deflação** — fatores oficiais `CO2e` (efetivos) e `CO2` (habitual) do
  `deflator_PNADC_2025.xls`, aplicados **uma única vez**, por chave
  Ano×Trimestre×UF, a preços médios de 2025. Sem fator 1 por conveniência e sem
  dupla deflação (o motor recusa Parquets já deflacionados).
- **Agregação racial (3 grupos)** — `Brancos = Branca(1)+Amarela(3)`;
  `Negros = Preta(2)+Parda(4)`; `Indígenas(5)` separado. As 5 categorias
  oficiais (`raca5`) ficam apenas para auditoria.
- **Dois perfis** — `figuras`: 25–64 anos na força de trabalho (universo
  principal dos números e das Figuras 4.1–4.15, aproximação explícita do
  recorte de Galor–Wainstock); `monografia` (perfil ampliado): 14+ para
  rendas individuais e moradores elegíveis de todas as idades para as
  domiciliares (Tabela B.3). Não misturar coeficientes dos dois perfis.
- **Domínios** — Brasil, 27 UFs e recortes: sexo, faixas etárias (25–34…55–64),
  ensino superior completo (VD3004), 3 grupamentos ocupacionais de VD4011
  (Direção/profissões/técnicos 1–3; Administração/serviços/operação 4, 5, 8;
  Agropecuária/ofícios/elementares 6, 7, 9), posição na ocupação VD4007
  (assalariados 1; autônomos+empregadores 2–3; familiares auxiliares fora) e
  área urbana/rural (V1022). Cada domínio tem partição e índice próprios —
  não somam para o nacional.
- **Theil T e L ponderados com decomposição exata** — `T = Σ s_g·T_g + Σ s_g·ln(μ_g/μ)`
  (participação na renda) e `L = Σ p_g·L_g + Σ p_g·ln(μ/μ_g)` (participação
  populacional), calculados na mesma amostra positiva de cada conceito, sem
  constantes artificiais. Participações só quando o índice total supera 1e-12.
  Parcela por grupo racial: `s_g·T_g` e `p_g·L_g` (figuras f10).
- **Inferência por linearização de Taylor** — índices escritos como funções
  diferenciáveis dos totais de Horvitz–Thompson por grupo (W, S, Σw·y·ln y,
  Σw·ln y); variância `J·V̂(θ̂)·Jᵀ` com covariância conjunta estimada por
  UPA/estrato (svydesign com `V1032`, `nest=TRUE`, sem FPC), quadro completo
  mantido nos domínios (influências nulas fora, nunca renda zero imputada).
  IC95: `ponto ± 1,959964·EP`, **sem truncamento**. UPAs solitárias:
  `survey.lonely.psu="adjust"` na especificação principal (sensibilidade `"average"`
  documentada; `survey.adjust.domain.lonely=FALSE`). EP não identificável → NA
  (nunca inventado); pontuais calculáveis nunca são suprimidos.
- **Malha dos mapas** — 27 UFs, geobr/IBGE (ano 2022 para os mapas de 2012 e 2025).

Documentação de fundo: `docs/` (decisões metodológicas, fórmulas de Taylor,
auditoria das 14 figuras, correções aplicadas e notas de reprodução).

## Como reproduzir

Requisitos: R >= 4.1 (~2,5 GB para os ZIPs; ~35 GB livres para TXTs+Parquets).

```bash
# 0) Dependencias (uma vez por ambiente)
Rscript instalar_pacotes.R

# 1) Microdados oficiais em dados/zip_files/ (~2,5 GB)
Rscript baixar_microdados.R           # ou baixe manualmente do FTP do IBGE (ver dados/README.md)

# 2) Etapa 1 - construir as bases anuais (ZIP -> TXT -> Parquet nominal + auditorias)
Rscript construir_bases.R             # todos os anos; ou: Rscript construir_bases.R 2025
#    Ao final, os hashes sao comparados com dados/manifest_parquets_referencia.csv
#    (reproducao byte a byte das bases usadas na monografia).

# 3) Motor analitico: tratamento, deflacao, Theil T/L, Taylor, tabelas e figuras
Rscript run.R 2025                    # piloto recomendado
Rscript run.R                         # 2012:2025 (ambos os perfis)

# 4) Parcelas intragrupo por grupo racial (figuras f10)
Rscript parcelas_intragrupo.R

# 5) Sem reprocessar Parquets:
Rscript replot.R                      # regera f01-f09 + mapas a partir dos CSVs
Rscript run_sensibilidade_lonely.R average 2025   # sensibilidade lonely PSU
```

Testes: `run.R` executa `tests/run_synthetic_tests.R` antes de qualquer
processamento (`run_tests_first=TRUE`). Suítes adicionais:
`tests/test_parcelas_intragrupo.R`, `tests/test_outputs_integridade.R`,
`tests/test_prepare_eligibilidade.R`, `tests/test_diagnostics.R`,
`tests/test_comparacao_sensibilidade.R` e `tests/test_filtros_data_table.py`.

Configuração: altere apenas `config/config.R` (ou as variáveis `PNAD_RAIZ`,
`PNAD_DATA_SUBDIR`, `PNAD_DEFLATOR`). Os scripts não usam `setwd()` e localizam
a própria pasta; nunca escrevem nos Parquets originais.

### Etapas em correspondência com o capítulo 3

| Etapa | Seção da monografia | Código |
|---|---|---|
| Bases anuais: ZIP→TXT→Parquet com flags de zero | 3.1 (base de dados); 3.2 (zeros→NA) | `construir_bases.R` + `R/construir_bases/` |
| Leitura estrita + validação de chaves/visitas/pesos | 3.1.1 | `R/01_load_data.R` |
| Deflação única (CO2/CO2e) e conceitos de renda; zero→NA; ETRPC/HTRPC; agregação racial e domínios | 3.2 (eq. 3.1–3.2); 3.2.1 | `R/02_prepare.R` |
| Theil T/L com decomposição exata (eq. 3.3–3.7) | 3.3 | `R/03_theil_taylor.R`, `R/04_process.R` |
| Linearização de Taylor (eq. 3.8; Apêndice A) | 3.4 | `R/03_theil_taylor.R` (gradientes × svytotal) |
| Tabelas (4.1, 4.2, B.1–B.3) | 4.1–4.4 | `tabelas/decomposicoes_*.csv` (ver `resultados/README.md`) |
| Figuras 4.1–4.15 e mapas | 4.1–4.4 | `R/05_plots.R` (f01–f10) + `parcelas_intragrupo.R` |
| Diagnóstico de EP/IC | 3.4 e Apêndice A.7 | `R/06_diagnostics.R`, `diagnostico_*.R` |

## Resultados incluídos

`resultados/` congela os produtos usados na monografia (ver
`resultados/README.md` para a correspondência figura a figura e tabela a
tabela): figuras f01–f10 em PDF/PNG/SVG, mapas f07, 44 CSVs de tabelas,
84 CSVs de auditoria, sensibilidade `adjust×average`, revisão final, auditorias
de perdas amostrais e da "Etapa 1" (com gráficos em padrão monografia),
além dos logs das execuções originais.

## Limitações (como declarado na monografia)

Universo de renda estritamente positiva é escolha do estudo (não representativo
de toda a população); a ETRPC restritiva gera seleção documentada (155 mil
domicílios excluídos em 2025); subdeclaração/topo não corrigidas nem integradas
a registros fiscais; Theil não decomposta dinamicamente; comparações entre anos
são descritivas (rotação amostral não modelada); agregação estadual (UFs) não é
equivalente às PUMAs americanas; classificação racial brasileira não equivale a
ancestralidade americana; linearização de Taylor aproximada ao desenho público
(não reproduz EPs oficiais por replicação do IBGE).

## Citação

Silva, Luiz Mario Andrade Gomes da. *Anatomia da Desigualdade Brasileira*.
Monografia (Bacharelado em Ciências Econômicas) — Universidade de Brasília,
2026. Orientador: Carlos Alberto Ramos.

Referência teórica adaptada: Galor, O.; Wainstock, D. C. *Anatomy of US
Inequality*. NBER Working Paper 34558, 2025. https://www.nber.org/papers/w34558

Dados: IBGE, PNAD Contínua — microdados anuais por visita, dicionários,
input cards, deflatores e malha geográfica (dados abertos; citar a fonte).

## Licença

Código e material do repositório: [MIT](LICENSE). Os dados oficiais do IBGE
inclusos em `dados/docs/` pertencem ao IBGE (ver `dados/README.md`). Os
resultados decorrem de elaboração própria a partir desses microdados.
