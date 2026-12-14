# Relatório técnico — Revisão final, auditoria e padronização (21/11/2026)

Escopo: terminologia dos grupamentos ocupacionais (VD4011), padronização das 11
figuras, auditoria das rendas domiciliares ETRPC/EDTPC, atualização da
documentação e testes automatizados no `PNAD_Taylor_Repo`.

Fluxo de trabalho adotado (auditável): (1) leitura integral dos scripts,
configuração, documentação e arquivos de auditoria; (2) investigação dos
scripts originais como referência (sem modificá-los); (3) backup completo
pré-modificação; (4) documentação formal do erro ANTES da correção;
(5) validação em execução isolada; (6) reprocessamento oficial integral;
(7) testes automatizados; (8) este relatório.

---

## 1. Problemas identificados

### P1 — Bug de elegibilidade domiciliar (V2005 como texto) — CRÍTICO

O Parquet entrega `V2005` (condição no domicílio) como **texto com zero à
esquerda** ("01"–"19"). Em `R/02_prepare.R`, a expressão `V2005 %in% 1:16`
comparava texto com inteiros e **retinha apenas os códigos "10"–"16"**
(outro parente, agregado, pensionista, empregado doméstico e parente),
descartando responsáveis, cônjuges, filhos etc. Efeitos em 2025: apenas
29.078 pessoas elegíveis (contra 408.243 corretas) e análises de ETRPC
com n=3.604 (contra 75.282), Kish efetivo 1,8 mil e EP ≈ 1,17 p.p. —
subamostra seletiva que elevou artificialmente as participações intragrupo
para 94,54% (ETRPC) e 94,30% (EDTPC). O mesmo defeito afetou **todos os anos
2012–2025 processados antes de 21/11/2026**. A mesma classe de problema já
havia sido corrigida isoladamente para `VD4011` (`VD4011_cod`), mas `V2005`
havia passado despercebida; os testes usavam V2005 numérico e não a capturavam.

### P2 — Nomenclatura ocupacional indevida

As três categorias analíticas da VD4011 eram rotuladas "Qualificação
alta/média/baixa" e, depois de primeira troca parcial, "Direção e técnicos
(Alta)", "Administração, serviços e operação (média)", "Agropecuária,
ofícios e ocupações elementares (baixa)". Os rótulos sugeriam uma
classificação oficial de qualificação, o que é metodologicamente incorreto.

### P3 — Padronização incompleta das figuras

Títulos/subtítulos sem acentuação ("Desigualdade e participacao", "Area de
residencia", "Faixas etarias" etc.), na contramão do padrão exigido (português
correto); subtítulo genérico não explicitava que a decomposição na f04b é
racial **dentro** de cada grupamento ocupacional.

### P4 — Documentação desatualizada

README ainda declarava `survey.lonely.psu='fail'` como padrão, enquanto a
configuração oficial vigente é `adjust` (com sensibilidade ante `average`
documentada), e não registrava a nomenclatura definitiva dos grupamentos.

### P5 — Lacunas de teste

Não havia regressão para códigos textuais de V2005 (fator que permitiu P1),
nem teste de integridade dos outputs (identidades, EP×IC, presença de
figuras, consolidação).

## 2. Correções implementadas

| # | Correção | Natureza | Arquivos |
|---|---|---|---|
| C1 | `as_int_code()`: conversão explícita de códigos categóricos textuais (V2005, V2007, V2010, VD3004, VD4001, VD4007, V1022) **antes de qualquer comparação**, com alerta para códigos não numéricos | **Operacional** (restaura comportamento metodológico pretendido; afeta os PONTUAIS de ETRPC/EDTPC/HTRPC — sinalizada antes, ver §6) | `R/02_prepare.R` |
| C2 | Rótulos finais das três categorias ocupacionais (sem "(Alta)/(média)/(baixa)") + comentário de agregação analítica | Apresentação | `R/02_prepare.R` |
| C3 | Título f04b "Grupamentos ocupacionais — ETT, 2025" + subtítulo explicitando decomposição racial dentro de cada grupamento e não-classificação de qualificação | Apresentação | `R/05_plots.R` |
| C4 | Acentuação e concisão de títulos/subtítulos/legendas em f01–f09 e mapas f07 | Apresentação | `R/05_plots.R` |
| C5 | Regressão do V2005 textual; cobertura integral 01–11 da VD4011; visitas 2012–2019/2022–2025; coerência ponto×EP×IC95; `as_int_code` | Testes | `tests/test_prepare_eligibilidade.R`, `tests/run_synthetic_tests.R` |
| C6 | Teste de integridade dos outputs (identidades, EP×IC, anos, rótulos, figuras, consolidado↔anuais) | Testes | `tests/test_outputs_integridade.R` (novo) |
| C7 | Auditoria reproduzível em diretório isolado | Auditoria | `audit_rendas_2025.R` (novo) |
| C8 | Documentação: auditoria ETRPC/EDTPC, grupamentos ocupacionais, regra de códigos textuais, política lonely=adjust,README de revisão | Documentação | `docs/AUDITORIA_RENDIMENTOS_DOMICILIARES.md` (novo), `docs/DECISOES_METODOLOGICAS.md` (§7–§8), `README.md` |

Não houve alteração de: fórmulas do Theil (T/L), gradientes, matriz conjunta de
Taylor, estratos/UPAs/pesos, `survey.lonely.psu="adjust"`, ICs normais 95%,
regra zeros→NA, deflatores, universos, partição racial (1+3 | 2+4 | 5),
política de visitas (A5 apenas 2020–2021), nem dos códigos que compõem cada
grupamento ocupacional. O nome do arquivo `f04b_qualificacao.*` foi mantido
por compatibilidade com referências existentes (permitido pela especificação).

## 3. Arquivos alterados/criados

- Modificados: `R/02_prepare.R`, `R/05_plots.R`, `README.md`,
  `docs/DECISOES_METODOLOGICAS.md`, `tests/run_synthetic_tests.R`,
  `tests/test_prepare_eligibilidade.R`.
- Criados: `audit_rendas_2025.R`, `tests/test_outputs_integridade.R`,
  `docs/AUDITORIA_RENDIMENTOS_DOMICILIARES.md`, este relatório.
- Regenerados pelo reprocessamento oficial: `outputs/tabelas/decomposicoes_*.csv`,
  `grupos_*.csv`, `decomposicoes_todos_anos.csv`, `outputs/auditoria/*.csv`
  (zeros, cobertura, ocupacoes_codigos, diagnostico_ep), figuras f01–f09
  (PDF/PNG/SVG) e mapas f07 (PDF/PNG/SVG).
- Backup integral pré-revisão (código + outputs): `_backup_revisao_final_2026-11-21/`.
- Não alterados: `config/config.R`, `R/00_utility.R`, `R/01_load_data.R`,
  `R/03_theil_taylor.R`, `R/04_process.R`, `R/06_diagnostics.R`, `run.R`,
  `replot.R`, `run_sensibilidade_lonely.R`, `referencias/` e os scripts
  originais de referência (`pnad_modular_package/R`).

## 4. Auditoria ETRPC/EDTPC — situação: RESOLVIDA (erro efetivo corrigido)

Documentada em `docs/AUDITORIA_RENDIMENTOS_DOMICILIARES.md`. Síntese:

- **A. Definições**: ETRPC = Σ ETT (VD4020×CO2e, estritamente positiva) dos
  adultos 14+ elegíveis com TODOS os valores observados ÷ nº de moradores
  elegíveis; EDTPC = VD5002×CO2e (definição oficial IBGE), atribuída a
  elegíveis; domicílio inteiro `NA` quando falta renda observada de adulto
  (regra estrita INTENCIONAL, idêntica à do processamento anterior; sem
  relaxamento). NA preservado; zeros → NA após contabilização em `zeros_*.csv`.
- **B. Construção domiciliar**: chave `Ano_Trimestre_UF_UPA_V1008_V1014`;
  unicidade validada em `read_year`; sem duplicações; denominador = todos os
  elegíveis (menores incluídos, sem renda fictícia).
- **C. Zeros/ausentes**: regra metodológica preservada e verificada; perdas da
  regra estrita quantificadas por domicílio na auditoria (sem alteração).
- **D. Deflatores**: join estrito (Ano, Trimestre, UF) com inteiros nos dois
  lados; CO2e para efetivos (VD4017/VD4020/VD4022/VD5002), CO2 para habitual
  (VD4019); 108 combinações/ano completas.
- **E. Universo**: a estimativa usa 25–64 anos na força de trabalho
  (`universo_figuras`); a CONSTRUÇÃO domiciliar mantém rendimentos de todos os
  moradores elegíveis (contagem de adultos fora do corte registrada na
  auditoria).
- **F. Comparação histórica**: a divergência 92,95→94,54 (ETRPC) e
  91,78→94,30 (EDTPC) é integralmente explicada por **alteração na população
  elegível (bug V2005)** — itens 3–6 da decomposição solicitada (construção,
  deflatores, raça, filtros) zerados pela igualdade exata de ETP/ETT/ETF entre
  as versões.

**Validação (execução isolada, antes do reprocessamento):** ETRPC/figuras
92,9494% (n=75.282) e EDTPC/figuras 91,7761% (n=158.168) — coincidência
EXATA (4 casas) com o processamento antigo; EPs 0,5532/0,4029 vs bootstrap
0,5245/0,3900 (diferença esperada entre estimadores de variância). Arquivos:
`outputs/auditoria/auditoria_ETRPC_EDTPC_2025.csv`,
`outputs/auditoria/comparacao_rendas_domiciliares_2025.csv`,
`outputs/auditoria/etrpc_edtpc_2025/`.

## 5. Mudanças metodológicas: NENHUMA

A correção C1 é **operacional** (tipagem de códigos), mas — por afetar os
valores pontuais de ETRPC/EDTPC/HTRPC — foi sinalizada formalmente ANTES da
implementação, conforme regem as instruções: `docs/AUDITORIA_RENDIMENTOS_DOMICILIARES.md`
seções 1, 6 e 7 (diagnóstico, correção proposta e critérios de aceite) foram
emitidos antes da correção e da reexecução. Estatísticas de trabalho (ETP,
ETT, ETF) permanecem bit a bit idênticas (verificável contra o backup).
Nenhum resultado foi "forçado" a coincidir com figuras anteriores: a
convergência (92,9494/91,7761) resultou da eliminação do bug.

## 6. Comparação entre estimativas antigas e novas

### 6.1 Ano 2025, Brasil, Theil T, parcela intragrupo (validada na execução isolada)

| Conceito | Perfil | Antiga c/ bug | Nova (corrigida) | Processamento anterior (bootstrap) |
|---|---|---:|---:|---:|
| ETRPC | figuras | 94,5389% (n=3.604; EP 1,169) | **92,9494%** (n=75.282; EP 0,553) | 92,9494% (n=75.282; EP 0,524) |
| EDTPC | figuras | 94,3005% (n=5.131; EP 1,185) | **91,7761%** (n=158.168; EP 0,403) | 91,7761% (n=158.168; EP 0,390) |
| HTRPC | monografia | 96,4405% (n=7.114; EP 0,785) | **92,3661%** (n=119.063; EP 0,388) | — |
| EDTPC | monografia | 95,2782% (n=28.782; EP 0,703) | **91,5017%** (n=402.347; EP 0,292) | — |

### 6.2 Série 2012–2025 pós-reprocessamento oficial

| Ano | ETRPC (%) | n ETRPC | EDTPC (%) | n EDTPC | ETT (%) — inalterado |
|---:|---:|---:|---:|---:|---:|
| 2012 | 91,38 | 58.247 | 90,62 | 159.815 | 92,56 |
| 2013 | 91,97 | 62.158 | 90,34 | 166.737 | 92,50 |
| 2014 | 91,00 | 63.095 | 90,19 | 170.356 | 92,32 |
| 2015 | 92,21 | 62.569 | 90,87 | 169.905 | 92,75 |
| 2016 | 90,81 | 62.411 | 89,45 | 170.848 | 91,50 |
| 2017 | 92,80 | 62.103 | 91,06 | 169.624 | 92,79 |
| 2018 | 92,44 | 63.032 | 90,95 | 167.877 | 92,94 |
| 2019 | 91,63 | 64.023 | 90,68 | 166.552 | 92,77 |
| 2020 | 92,41 | 45.025 | 91,39 | 127.624 | 93,07 |
| 2021 | 91,94 | 43.482 | 90,86 | 122.438 | 93,12 |
| 2022 | 92,97 | 58.280 | 91,80 | 140.916 | 93,85 |
| 2023 | 92,18 | 62.857 | 91,17 | 143.516 | 93,14 |
| 2024 | 93,20 | 66.044 | 92,01 | 145.609 | 93,42 |
| 2025 | 92,95 | 75.282 | 91,78 | 158.168 | 93,38 |

Verificações de invariância contra o backup (todas as chaves, 2012–2025):

- **ETP/ETT/ETF: 9.520 linhas por conceito com diferença máxima = 0 e zero
  linhas alteradas** — as estatísticas individuais não dependem de V2005 e
  permaneceram bit a bit idênticas.
- ETRPC/EDTPC/HTRPC: 100% das linhas alteradas em todos os anos e domínios
  (efeito do bug), com diferenças de até 56,3 p.p. (ETRPC), 38,4 p.p. (EDTPC)
  e 32,9 p.p. (HTRPC) nos domínios menores (UF × recorte).
- Kish 2025 de ETRPC/figuras = 34.879, idêntico ao do processamento anterior —
  mesma amostra efetiva após a correção.
- Após o reprocessamento, **100% das estimativas possuem EP/IC95**
  (`outputs/auditoria/diagnostico_ep_ausente.csv` com 0 linhas).

## 7. Figuras reproduzidas

11 famílias + 3 mapas, nos formatos PDF (vetorial), PNG (300 dpi) e SVG, em
`outputs/figuras/{PDF,PNG,SVG}` e `outputs/mapas/{PDF,PNG,SVG}`:
f01_conceitos, f02_trajetorias (faixa cinza identificando A5 em 2020–2021),
f03_cinco_series, f04a_escolaridade, f04b_qualificacao (subplots por
grupamento, subtítulo metodológico), f05a_sexo, f05b_faixa_etaria,
f06a_posicao, f06b_area, f08_uf_incerteza (ordenada pelo ponto; linha
pontilhada Brasil; IC95 Taylor não truncados), f09_theil_l (T × L, amostras
positivas), f07_mapa_{2012,2025} e f07_mapas_2012_2025.

Padrão mantido: `ggplot2` + `ggthemes::theme_stata()`; cores consistentes
(Entre `#A0A0A0`, Dentro `#B72A31`, Total `#4E6580`) via `COLOR_COMP`; fonte
base 11 (títulos 14); `geom_errorbar(orientation="y")` — **sem
`geom_errorbarh()`** em todo o repositório (verificado por busca); eixos com
limites automáticos (sem truncamento de IC); IC95% declarados em legenda e
caption; pontos sem EP permanecem visíveis com aviso "ATENÇÃO".

## 8. Testes automatizados

### 8.1 Executados (21/11/2026)

- `tests/run_synthetic_tests.R` — **APROVADO** (gradientes numéricos,
  identidades, limpeza de renda, y<1 sem `pmax(y,1)`, chaves de deflator,
  visitas A1/A5 na cobertura integral 2012–2025, `as_int_code`, coerência
  ponto×EP×IC95, integração `survey` com `lonely_psu` da configuração).
- `tests/test_prepare_eligibilidade.R` — **APROVADO** (3 blocos: elegibilidade
  numérica; regressão do V2005 textual "01"/"03"/"17"/"10"; correspondência
  integral dos códigos VD4011 "01"–"11" às três categorias finais).
- `tests/test_outputs_integridade.R` — **APROVADO** (executado em 21/11/2026,
  após o reprocessamento): identidades aditivas (tol. 1e-7), parcelas somando
  100 (tol. 1e-6) e em (0,100], coerência ponto×EP×IC95 normal (tol. 1e-9),
  anos 2012–2025 completos, consolidado ≡ união exata dos CSVs anuais
  (tol. 1e-9, mesmo padrão de NA), rótulos ocupacionais exatamente iguais às
  três categorias finais (sem "Qualificação"/"(Alta)"/"(média)"/"(baixa)"),
  11 figuras presentes em PDF+PNG e mapas f07 presentes (regenerados com
  malha geobr 2022).
- Controle de sensibilidade (`run_sensibilidade_lonely.R`, parte B) exige
  pontuais idênticos entre `adjust` e `average` com mesmo código/anos;
  `tests/test_comparacao_sensibilidade.R` fixa a regra de EP≠ponto.

### 8.2 Cobertura dos requisitos exigidos

| Requisito | Onde é verificado |
|---|---|
| 1. Identidade aditiva T/L | `run_synthetic_tests` + assert por ano em `04_process.R:84` + `test_outputs_integridade` (1) |
| 2. Pontuais preservados ao trocar UPA única | `run_sensibilidade_lonely.R` controle B + `test_comparacao_sensibilidade.R` |
| 3. Variância↔EP↔IC coerentes | `run_synthetic_tests` (novo bloco ci) + `test_outputs_integridade` (2) |
| 4. Sem substituição de rendas <R$1 em log | `run_synthetic_tests` (y=0,2…7) + `03_theil_taylor.R:95-99` |
| 5. Cobertura da classificação ocupacional | `test_prepare_eligibilidade` (bloco 01–11) + `ocupacoes_codigos_*.csv` |
| 6. Classificação racial 1+3/2+4/5 | `run_synthetic_tests` (`agrupar_raca`) |
| 7. Visitas 2012–2025 | `run_synthetic_tests` (cobertura integral) + `read_year` (V1016) |
| 8. Integridade domiciliar/denominadores | `test_prepare_eligibilidade` + auditoria `resumo_domicilios_2025.csv` |
| 9. CSV↔figuras correspondentes | Figuras lidas diretamente do consolidado (`replot.R`); `test_outputs_integridade` garante consolidado↔anuais idênticos e valores coerentes |
| 10. PDFs/PNGs existentes | `test_outputs_integridade` (6) |

## 9. Sensibilidade lonely PSU

Política oficial `adjust` preservada (config). Reexecutada após a correção, em
diretórios isolados (`run_sensibilidade_lonely.R adjust 2025` e `... average 2025`,
com manifests idênticos de código):

- **Controle aprovado**: 3.550 estimativas pontuais idênticas entre `adjust` e
  `average` (tolerância 1e-8); ambos os cenários coincidem integralmente com o
  CSV principal oficial — a troca do tratamento de UPA única afeta apenas a
  variância, nunca os pontos.
- EPs (Brasil/figuras, parcela intragrupo, T, 2025): ETRPC 0,5532 (`adjust`) ×
  0,5552 (`average`); EDTPC 0,4029 × 0,4044; ETT 0,3277 × 0,3289 — diferenças
  inferiores a 0,4%, confirmando a robustez da escolha `adjust`.
- Arquivos: `outputs/sensibilidade_lonely/adjust/`,
  `outputs/sensibilidade_lonely/average/` e
  `outputs/sensibilidade_lonely/comparacao_adjust_average.csv`.

## 10. Pendências e limitações

1. **Capítulo LaTeX da monografia**: não há arquivos `.tex` escritos à mão no
   projeto — os `.tex` existentes sob `TCC_PNAD_2026/outputs/` são relatórios
   GERADOS pelos pipelines legados. O relatório `outputs/output_replicacao_paper/relatorio/replicacao_paper.tex`
   usa a terminologia antiga nas **linhas 283, 357, 431, 505 e 579**
   ("Qualificação baixa/média/alta"); deve ser atualizado no documento oficial
   da monografia (ou regenerado pelo pipeline legado com rótulos novos).
   `referencias/figuras/` mantém as 12 figuras antigas como referência visual.
2. EPs de Taylor ~5–7% maiores que os de bootstrap (0,553 vs 0,524; 0,403 vs
   0,390): diferença esperada entre estimadores de variância, documentada —
   não é pendência.
3. `Rscript run.R <ano>` reescreve `decomposicoes_todos_anos.csv` apenas com
   os anos da sessão: para testes isolados use `audit_rendas_2025.R` ou
   `run_sensibilidade_lonely.R` (ambos isolados por construção).
4. Relatórios de diagnóstico antigos (`docs/DIAGNOSTICO_*.md`) citam a
   nomenclatura "Qualificação" em contexto histórico; foram mantidos como
   registro datado (não reescritos).
5. `geobr` pode falhar quando TEMP está em forma de caminho curto (erro
   "Windows error 3"); se os mapas não forem emitidos num futuro `run.R`,
   defina `TMP`/`TEMP` em forma longa ou aponte `config$map_local` para a
   malha salva (`%TEMP%\opencode\malha_uf_2022.rds`).

## 11. Reprodutibilidade

```bash
# Testes (independentes de microdados; rodam em segundos)
Rscript tests\test_prepare_eligibilidade.R
Rscript tests\test_diagnostics.R
Rscript tests\test_outputs_integridade.R          # exige outputs processados
Rscript -e "source('config/config.R',local=FALSE);invisible(lapply(list.files('R',full.names=TRUE),function(f) source(f,local=FALSE,encoding='UTF-8')));source('tests/run_synthetic_tests.R',local=FALSE,encoding='UTF-8')"
# (run.R também executa a suite sintética antes de processar: run_tests_first=TRUE)

# Auditoria isolada de 2025 (NÃO altera resultados oficiais)
Rscript audit_rendas_2025.R

# Reprocessamento oficial integral 2012-2025 (substitui tabelas/figuras/mapas)
Rscript run.R

# Atenção: `Rscript run.R 2025` reprocessa só 2025 e REESCREVE o consolidado
# com apenas esse ano; para 2025 isolado prefira audit_rendas_2025.R.

# Regenerar somente os gráficos a partir dos CSVs
Rscript replot.R

# Sensibilidade lonely PSU (diretórios isolados, não oficiais)
Rscript run_sensibilidade_lonely.R adjust 2025
Rscript run_sensibilidade_lonely.R average 2025

# Consultar auditoria
#   outputs/auditoria/auditoria_ETRPC_EDTPC_2025.csv
#   outputs/auditoria/comparacao_rendas_domiciliares_2025.csv
#   outputs/auditoria/etrpc_edtpc_2025/decomposicoes_corrigidas_brasil_2025.csv
#   outputs/auditoria/etrpc_edtpc_2025/resumo_domicilios_2025.csv
#   docs/AUDITORIA_RENDIMENTOS_DOMICILIARES.md
# Backup pré-revisão: _backup_revisao_final_2026-11-21/
```

## 12. Resumo da execução

- **14 anos processados** (2012–2025; A5 apenas em 2020–2021, conforme a
  política de visitas), dois perfis, domínios Brasil/UF/recortes; consolidado
  com **49.700 estimativas** em `outputs/tabelas/decomposicoes_todos_anos.csv`.
- **100% das estimativas com EP/IC95% de Taylor**
  (`diagnostico_ep_ausente.csv` com 0 linhas) e **0 falhas** de decomposição
  no log do processamento ("FALHA": 0 ocorrências).
- **14 figuras reproduzidas**: as 11 famílias f01–f09 (PDF/PNG/SVG)
  regeneradas às 15:30 e os 3 mapas f07 (PDF/PNG/SVG) às 15:32 com a malha
  geobr 2022 (o `run.R` não reemitiu os mapas porque o geobr falhou com caminho
  TEMP curto; foram regenerados em seguida com TEMP em forma longa e a malha
  ficou cacheada em `malha_uf_2022.rds`).
- Cobertura 2025 (Brasil, domiciliares): n_dominio = **408.243** (monografia)
  e **159.374** (figuras) — exatamente os valores previstos na auditoria.
- Testes: 4 suítes aprovadas (sintética; elegibilidade com códigos textuais;
  diagnóstico de EP; integridade dos outputs).
- Sensibilidade adjust × average reexecutada e aprovada (§9).
- Rótulos antigos ("Qualificação"/"(Alta)/(média)/(baixa)") nos CSV oficiais:
  **0 ocorrências**. O diagnóstico pré-revisão
  `investigacao_ocupacao_elegiveis_2025.csv` (rótulos e números antigos) foi
  arquivado em `_backup_revisao_final_2026-11-21/` para não poluir a pasta
  oficial de auditoria.
- Avisos remanescentes: 11 `warnings` genéricos do R na sessão do run
  (primeira tentativa de malha geobr — resolvida — e mensagens de pacotes),
  sem efeito sobre estimativas; log integral em `outputs/run_revisao.err`.

## 13. Qualidade do código

Novas funções pequenas e nomeadas (`as_int_code`, bloco de auditoria
`audit_rendas_2025.R` com helpers `add`/`tag`/`pick`); filtros `data.table`
sempre explícitos (`coluna == TRUE/FALSE` — padrão verificado em todo o
repositório); sem variáveis globais novas; sem alteração silenciosa das
opções do `survey` (a opção `lonely.psu` é sempre configurada por `run_year`/
scripts dedicados a partir do `config`); sem `geom_errorbarh`; caminhos
relativos à raiz com suporte UNC preservado.
