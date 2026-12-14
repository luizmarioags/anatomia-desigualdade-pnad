# Auditoria dos rendimentos domiciliares ETRPC e EDTPC — PNAD Contínua 2025

**Data:** 21/11/2026
**Escopo:** investigação da divergência das participações intragrupo de 2025
(ETRPC 92,95% → 94,54%; EDTPC 91,78% → 94,30%) e verificação das definições de
renda domiciliar, universo, deflatores e regras de renda ausente/zero.
**Backups:** `_backup_revisao_final_2026-11-21/` (código e outputs anteriores).

---

## 1. Resumo executivo

- **A divergência não é metodológica: é um erro de processamento (bug).**
- Causa raiz: `V2005` (condição no domicílio) chega do Parquet como **texto com
  zero à esquerda** ("01"–"19"). A expressão `V2005 %in% 1:16` de
  `R/02_prepare.R` comparava texto com inteiros e **só retinha os códigos
  "10"–"16"** (outro parente, agregado, pensionista, empregado doméstico e
  parente), descartando responsáveis, cônjuges, filhos etc.
- A regra de construção domiciliar do repositório atual é **idêntica** à da
  versão anterior (`TCC_PNAD_2026/R/replicacao_paper`, origem dos valores
  92,95/91,78): mesma renda base (VD4020/VD5002 × CO2e), mesma limpeza
  (zero→NA), mesma regra estrita de domicílio, mesmo denominador (moradores
  elegíveis), mesma partição racial (1+3 | 2+4 | 5), mesmo peso (V1032).
- Correção aplicada (operacional): conversão explícita de códigos categóricos
  textuais para inteiro (`as_int_code()`), sem alterar fórmulas, filtros,
  deflatores, universo ou partição racial. Estimativas de ETP/ETT/ETF
  (individuais) não dependem de V2005 e não mudam.

## 2. Fórmulas vigentes (repositório atual)

Referências: `R/02_prepare.R`, `R/03_theil_taylor.R`, `R/04_process.R`.

```
clean_income(x)     : zero, negativo e não finito → NA (02_prepare.R:4-8)
ETT_i               = clean_income(VD4020_i) × CO2e        [efetivo, todos os trabalhos]
trabalho_habitual_i = clean_income(VD4019_i) × CO2          [habitual]
EDTPC_i             = clean_income(VD5002_i) × CO2e         [per capita IBGE]
elegivel_i          = (V2005_i ∈ 1..16)                      [moradores; códigos 17+ fora]
id_dom              = Ano_Trimestre_UF_UPA_V1008_V1014

Por domicílio d (02_prepare.R:105-118):
  E_d = {i : elegivel_i}                          (elegíveis, INCLUSIVE menores)
  A_d = {i ∈ E_d : idade_i ≥ 14 conhecida}
  ETRPC_d = NA  se (algum i ∈ E_d sem idade) ou (A_d vazio)
                   ou (∃ i ∈ A_d com ETT_i não positiva/ausente)
          = Σ_{i∈A_d} ETT_i / |E_d|  caso contrário    (02_prepare.R:111)
  HTRPC_d = idem com trabalho_habitual
  Atribuição apenas a i ∈ E_d; menores entram no denominador, sem renda zero.

Theil: momentos HT por grupo racial (W,S,Q,H) → decomposição exata
(03_theil_taylor.R:20-61); variância por linearização de Taylor sobre a matriz
conjunta de totais (G V(θ) G'); plano V1032/Estrato/UPA, nest=TRUE,
survey.lonely.psu="adjust"; IC95 normal ±1,95996×EP, sem truncamento.
Partição racial: Brancos=V2010∈{1,3}; Negros∈{2,4}; Indígenas=5.
```

## 3. Comparação com a versão anterior (origem dos 92,95/91,78)

| Etapa | `replicacao_paper` (antigo) | `PNAD_Taylor_Repo` (atual) |
|---|---|---|
| Conversão de tipos | `as.integer` em **todas** as variáveis-chave (02_fontes.R:43) | V2005 não convertido (**bug**); demais chaves sim |
| Elegibilidade | `V2005 %in% 1:16` após inteiro (02_fontes.R:46) | idem, mas sobre texto |
| ETT/EDTPC | VD4020/VD5002 × CO2e, zero→NA (02_fontes.R:49-50; 01_contexto.R:17-18) | idem |
| Soma domiciliar | adultos 14+; domicílio NA se qualquer adulto sem renda positiva (02_fontes.R:51-56) | idem |
| Denominador | nº de moradores elegíveis (02_fontes.R:53) | idem |
| Partição racial | Branco(1,3)/Pretos(2,4)/Indígenas(5) (02_fontes.R:57) | idem (rótulo "Negros") |
| Universo da estimativa | 25–64 & VD4001==1 + universo da renda (02_fontes.R:64,69) | idem (`universo_figuras`) |
| Deflator | `deflator_PNADC_2025.xls`, CO2e (02_fontes.R:30-36) | idem |
| Variância | 200 pesos bootstrap V1032xxx (mse, 1/199) | **Taylor** (diferença esperada só no EP) |

Conclusão da seção: **regras equivalentes**; qualquer divergência de ponto
estimado só pode vir do bug de tipo de V2005 (ou de mudança de dados — excluída:
os `n` de ETP/ETT/ETF coincidem exatamente com o antigo, ex. ETP com raça
= 146.768 nos dois).

## 4. Prova do bug (2025, `PNADC_2025_A1.parquet`)

`V2005` é `character` com valores "01"–"19". Em R, `"01" %in% 1:16` é `FALSE`
e `"10" %in% 1:16` é `TRUE`. Efeitos registrados nos CSVs oficiais atuais
(com bug) vs. valores esperados (conversão correta / processamento antigo):

| Métrica (2025) | Com bug (registrado) | Esperado/correção |
|---|---:|---:|
| Elegíveis domiciliares (4 trimestres) | 29.078 | **408.243** |
| Elegíveis ∩ universo figuras | 5.157 | **159.374** |
| n da decomposição ETRPC (figuras) | 3.604 | **75.282** (antigo: 75.282) |
| n da decomposição EDTPC (figuras) | 5.131 | **158.168** (antigo: 158.168) |
| n da decomposição ETRPC (monografia) | 7.114 (HTRPC) | — |
| Kish efetivo ETRPC (figuras) | 1.843 | ~34.879 (antigo) |
| EP ETRPC (figuras) | 1,169 p.p. | 0,524 p.p. (bootstrap antigo) |
| Parcela intragrupo ETRPC | 94,54% | 92,95% |
| Parcela intragrupo EDTPC | 94,30% | 91,78% |

A subamostragem para códigos 10–16 é **seletiva** (composição domiciliar
atípica), o que explica a elevação da parcela intragrupo e o Kish/EP
distorcidos. `cobertura_2025.csv` (bug) e o Parquet reproduzem esses números
exatamente; o mesmo padrão vale para todos os anos 2012–2025 processados até
21/11/2026.

Registro de consistência adicional: ETP/ETT/ETF da execução atual coincidem com
o processamento antigo (mesmos `n`, mesmas rendas médias) — logo os dados, a
limpeza, os deflatores e a partição racial NÃO explicam a divergência; apenas a
elegibilidade dependente de V2005 diverge.

## 5. Verificações solicitadas (A–F)

- **A. Definições**: §2. Iguais à metodologia escrita e ao `replicacao_paper`
  (ETRPC construída; EDTPC = VD5002 deflacionada, definição oficial do IBGE).
- **B. Construção domiciliar**: chave `id_dom` inclui Ano, Trimestre, UF, UPA,
  V1008 e V1014 (não mistura domicílios nem trimestres); sem duplicidades
  (`read_year` valida unicidade individual por Ano_Trimestre_UF_UPA_V1008_V1014_V2003);
  numerador = só adultos 14+ com renda observada; denominador = todos os
  elegíveis; atribuição apenas a elegíveis.
- **C. Zeros e ausentes**: zeros originais contabilizados em
  `auditoria/zeros_*.csv` **antes** de virarem NA; NA preservado; sem imputação
  de zero; amostra estritamente positiva; sem soma de constante em log
  (03_theil_taylor.R:95-99). A regra "domicílio inteiro NA se qualquer adulto
  elegível não tem renda positiva observada" é **intencional e igual à versão
  anterior**; as perdas correspondentes são quantificadas na execução isolada
  (§7) e preservadas — não houve relaxamento.
- **D. Deflatores**: CO2e aplicado a efetivos (VD4017, VD4020, VD4022, VD5002);
  CO2 a habitual (VD4019) — conforme `DECISOES_METODOLOGICAS.md` §4. Join
  estrito por (Ano, Trimestre, UF) com `integer_key_strict` nos dois lados;
  108 combinações por ano (4 trimestres × 27 UFs) sempre completas; nenhuma
  imputação de fator 1.
- **E. Universo**: a **estimativa** usa 25–64 anos na força de trabalho
  (`universo_figuras`, perfil figuras), mas a **construção** do rendimento
  domiciliar soma rendimentos de TODOS os moradores elegíveis (inclusive fora do
  corte 25–64 e fora da força de trabalho) — verificado na execução isolada; a
  construção não exclui rendimentos de moradores fora do recorte analítico.
- **F. Comparação histórica**: a divergência de 92,95→94,54 (ETRPC) e
  91,78→94,30 (EDTPC) é integralmente explicada pelo bug de elegibilidade
  (item 1 da decomposição: alteração na população elegível). Não há evidência
  de alteração simultânea de construção de renda, deflacionamento,
  classificação racial ou filtros finais (itens 3–6), cujos efeitos estão
  zerados pela igualdade de ETP/ETT/ETF.

## 6. Correção implementada

1. `R/02_prepare.R`: nova função `as_int_code()` converte códigos categóricos
   textuais (com alerta para valores não numéricos) aplicada a
   `V2005, V2007, V2010, VD3004, VD4001, VD4007, V1022` **antes de qualquer
   comparação**; `VD4011` já possuía conversão equivalente (`VD4011_cod`).
2. Nenhuma alteração de: fórmulas do Theil, gradientes, regra de zeros/NA,
   deflatores, universo, partição racial, peso, estratos/UPAs, política
   `lonely_psu="adjust"`, ICs normais.
3. Testes novos: regressão com V2005 textual (`tests/test_prepare_eligibilidade.R`),
   coerência EP/IC e integridade de outputs (`tests/test_outputs_integridade.R`).

## 7. Protocolo de validação (execução isolada, SEM SUBSTITUIR resultados oficiais)

Script `audit_rendas_2025.R` (reproduzível), que grava:

```
outputs/auditoria/auditoria_ETRPC_EDTPC_2025.csv
outputs/auditoria/comparacao_rendas_domiciliares_2025.csv   [+ pasta isolada etrpc_edtpc_2025/]
```

Critérios de aceite antes do reprocessamento oficial de 2012–2025:
`n_dominio(ETRPC, figuras) ≈ 75.282`; `parcela ≈ 92,9494` (tol. 0,01 p.p.);
`n_dominio(EDTPC, figuras) ≈ 158.168`; `parcela ≈ 91,7761` (tol. 0,01 p.p.);
Sobreposições: bug ⊂ corrigido. Diferenças remanescentes esperadas APENAS em
EP/IC (bootstrap × Taylor são estimadores de variância distintos).

## 8. Impacto (o que precisa ser reprocessado)

- **Todos os anos 2012–2025**: linhas ETRPC, HTRPC e EDTPC (ambos os perfis,
  todos os domínios), `cobertura_*.csv`, `grupos_*.csv` desses conceitos,
  `decomposicoes_todos_anos.csv` e diagnósticos de EP. ETP/ETT/ETF não mudam
  (verificação automática pós-rodada em `tests/test_outputs_integridade.R`).
- **Figuras afetadas nos valores**: f01 (ETRPC/EDTPC), f02 (painel EDTPC),
  f03 (séries ETRPC/EDTPC), f09 (Theil T × L). f04a/f04b, f05a/b, f06a/b, f08
  e f07 usam ETT e permanecem com os mesmos valores (reemitidas na mesma
  execução).
- **Sensibilidade lonely PSU** (`outputs/sensibilidade_lonely/`) deve ser
  reexecutada para 2025 (adjust e average) após a correção.

## 9. Resultados da validação (execução isolada, 21/11/2026)

`Rscript audit_rendas_2025.R` — parcela intragrupo (Theil T, Brasil, 2025):

| Conceito | Perfil | Com bug (registrado) | **Corrigido (isolado)** | Antigo (bootstrap) |
|---|---|---:|---:|---:|
| ETRPC | figuras | 94,5389% (n=3.604) | **92,9494%** (n=**75.282**) | 92,9494% (n=75.282) |
| EDTPC | figuras | 94,3005% (n=5.131) | **91,7761%** (n=**158.168**) | 91,7761% (n=158.168) |
| HTRPC | monografia | 96,4405% (n=7.114) | **92,3661%** (n=119.063) | — |
| EDTPC | monografia | 95,2782% (n=28.782) | **91,5017%** (n=402.347) | — |

**Critérios de aceite totalmente atendidos**: `n` idênticos ao processamento
antigo e coincidência dos pontos a 4 casas decimais (tolerância especificada:
0,01 p.p.). Os EPs diferem do bootstrap antigo (ETRPC: 0,5532 vs 0,5245; EDTPC:
0,4029 vs 0,3900) — diferença esperada entre estimadores de variância
(Taylor × replicação), sem efeito sobre os pontuais. Arquivos:
`outputs/auditoria/auditoria_ETRPC_EDTPC_2025.csv`,
`outputs/auditoria/comparacao_rendas_domiciliares_2025.csv` e intermediários em
`outputs/auditoria/etrpc_edtpc_2025/`. **Correção aprovada; reprocessamento
oficial de 2012–2025 liberado.**

## 10. Preservação garantida

Taylor com matriz conjunta e gradientes analíticos; Theil T e L na mesma amostra
positiva; `survey.lonely.psu="adjust"` documentado com sensibilidade ante
`average`; IC95 normais sem truncamento; pontuais válidos nunca suprimidos por
amostra pequena; zeros/NA conforme metodologia; partição racial definitiva; sem
imputações. Nenhum resultado antigo foi "forçado": os valores convergem porque o
bug foi eliminado, não porque parâmetros foram ajustados.
