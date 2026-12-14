# ALTERAÇÕES METODOLÓGICAS — REGISTRO FORMAL (21/11/2026)

## 1. Resultado geral

**Nenhuma alteração metodológica ou estatística foi feita nesta revisão final.** Fórmulas dos índices, pesos (renda para Tei T; populacional para Theil L), gradientes analíticos, linearização de Taylor com matriz conjunta de covariâncias, IC95% normal, tratamento `survey.lonely.psu = "adjust"`, política de visitas (A5 somente em 2020–2021), agregação racial em 3 grupos, tratamento de zeros/ausentes e universos dos dois perfis permanecem exatamente como no processamento validado de 21/11/2026 (que corrigiu o bug V2005).

Todas as intervenções desta rodada foram **de apresentação e rotulação**, sem efeito sobre estimativas pontuais, erros-padrão ou intervalos. Provas: `outputs/revisao_final/auditoria/validacao_graficos.csv` (15/15 figuras, diferenças = 0 vs. CSV), testes de integridade aprovados e nenhum código de estimação alterado (`R/03_theil_taylor.R`, `R/04_process.R`, `R/00_utility.R`, `R/01_load_data.R` intocados).

## 2. Histórico registrado (contexto)

### 2.1 Correção do bug V2005 (rodada anterior, mesmo dia)

- **Mudança**: códigos categóricos textuais do Parquet ("01"…"19") passam a ser convertidos a inteiros (`as_int_code`) **antes** de qualquer comparação numérica (`R/02_prepare.R:104-107`). Anunciada formalmente **antes** da implementação em `docs/AUDITORIA_RENDIMENTOS_DOMICILIARES.md`.
- **Efeito**: elegibilidade domiciliar correta (V2005 1–16) e universos de rendas domiciliares completos. ETRPC/EDTPC/HTRPC passaram a usar as amostras corretas (ex. ETRPC: n 3.604 → 75.282 em 2025), convergindo **exatamente** ao processamento antigo de referência (92,9494% / 91,7761%).
- **Natureza**: correção de erro real de tipagem, não mudança de fórmula. ETP/ETT/ETF (individuais) não foram afetados (verificados bit a bit: diferença máxima = 0).

### 2.2 Sensibilidade lonely-PSU (rodada anterior)

- `adjust` (oficial) × `average`: 3.550 estimativas pontuais idênticas (tol. 1e-8); diferenças só em EPs (minúsculas). Decisão vigente `adjust` mantida. Nesta rodada, novas evidências: **0 estratos se tornam unitários dentro do domínio** figuras/ETT 2025 (`estratos_desenho_dominio_2025.csv`), pois a linearização usa o desenho completo com momentos zerados fora do domínio — `survey.adjust.domain.lonely` permanece sem efeito e `FALSE`.

## 3. Alterações de rotulação desta rodada (impacto numérico: NENHUM)

| Item | Antes | Depois | Onde |
|---|---|---|---|
| Posição na ocupação (VD4007 2:3) | "Autonomos e empregadores" | "Autônomos e empregadores" | `R/02_prepare.R:169-170` + patch textual em 54 CSVs (2.070 linhas da coluna `painel`) |
| Arquivo f04b | `f04b_qualificacao.*` (único) | **`f04b_grupamentos_ocupacionais.*`** (principal) + `f04b_qualificacao.*` (alias de compatibilidade) | `R/05_plots.R` |
| Subtítulo f04b | texto longo que excedia a margem | "Decomposição racial dentro de cada grupamento ocupacional (VD4011)." + nota inferior | `R/05_plots.R` |
| Painéis f04b | uma linha | duas linhas (`strwrap(24)`) | `R/05_plots.R` |
| Classes dos mapas | "ate 92%" | "Até 92%" (cortes numéricos preservados) | `R/05_plots.R` |
| Rótulos percentuais das figuras | ponto decimal | vírgula pt-BR ("92,95%"), 2 casas | `R/05_plots.R` (`fmt_pct`) |

O patch de CSVs alterou **apenas textos da coluna `painel`** de linhas com `dominio == "posicao"`; chaves numéricas, valores, EPs e ICs são byte-identical ao backup pré-patch (`_backup_revisao_final_2026-11-21/outputs_pos_reprocessamento_21-11/`).

## 4. Notas analíticas preservadas (não alteradas)

- **Galor-Wainstock** (decomposição entre/dentro) permanece distinta dos procedimentos de inferência da amostragem complexa (Taylor), como exigido.
- Theil L segue calculado sobre rendas estritamente positivas, **sem constantes** e **sem `log(pmax(y,1))`**; cada par T/L usa a mesma amostra positiva por conceito.
- A renda efetiva domiciliar per capita **oficial** (VD5002 → EDTPC) segue distinta da medida **construída** pelo projeto (ETRPC/HTRPC), documentadas em `outputs/revisao_final/auditoria/rendimentos_domiciliares.csv`.
- Indicadores complementares (Gini, Atkinson, Palma) **não foram estimados**; nenhum resultado deste conjunto deve ser apresentado como se existisse.

## 5. Onde está a prova de que nada numérico mudou

1. `tests/test_outputs_integridade.R` — identidade aditiva, soma das parcelas, EP×IC95 (crit. 1,95996398454005), anos 2012–2025, consolidado = união exata dos anuais, rótulos finais, presença das figuras.
2. `outputs/revisao_final/auditoria/validacao_graficos.csv` — cada figura reconstruída dos mesmos filtros, diferença = 0.
3. `outputs/revisao_final/auditoria/inventario_revisao_final.csv` — md5 de todo o código e dos insumos (parquets).
4. Backups integrais listados em `docs/AUDITORIA_FINAL_14_FIGURAS.md` §7.
