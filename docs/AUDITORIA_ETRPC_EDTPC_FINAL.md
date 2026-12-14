# AUDITORIA ETRPC/EDTPC — STATUS FINAL (21/11/2026)

## 1. Conclusão

A divergência que motivou a auditoria prioritária — participações intragrupo de 2025 de **94,54% (ETRPC)** e **94,30% (EDTPC)** na primeira versão, contra **92,95%** e **91,78%** do processamento de referência — está **explicada e encerrada**. A causa foi um único **bug de tipagem** (V2005 textual do Parquet), corrigido, validado isoladamente contra a referência e reprocessado oficialmente. **Não houve alteração de fórmulas para reproduzir resultados anteriores.**

Valores oficiais atuais (Theil T, parcela dentro, 2025, perfil figuras): **ETP 93,28% · ETT 93,38% · ETF 93,09% · ETRPC 92,95% · EDTPC 91,78%** — exatamente as referências da Etapa 4.

## 2. Causa raiz

O Parquet entrega `V2005` (condição no domicílio) como **texto com zero à esquerda** ("01"–"19"). A comparação `V2005 %in% 1:16` só retinha os códigos "10"–"16": elegibilidade domiciliar seletiva demais. Efeitos: domicílios elegíveis subestimados (figuras: 5.157 → 159.374 pessoas elegíveis em 2025), amostras de ETRPC/EDTPC seletivas (ETRPC n=3.604 → **75.282**; EDTPC n=5.131 → **158.168**; HTRPC n=7.114 → 119.063 no perfil monografia) e participações enviesadas (94,5389% → **92,9494%**; 94,3005% → **91,7761%**). Correção: `as_int_code()` converte V2005, V2007, V2010, V3004, V4001, V4007, V1022 antes de qualquer comparação (`R/02_prepare.R:104-107`), com regressão de teste dedicada.

## 3. Validação (execução isolada antes de substituir resultados)

Reprodução com o código corrigido vs. saída antiga do pipeline de referência (`figura_1b_*.csv`, bootstrap 200 réplicas, run `paper_20261116T002147`):

| Indicador (2025) | Corrigido (Taylor) | Referência antiga (bootstrap) | Diferença |
|---|---:|---:|---:|
| ETRPC parcela dentro | 92,9494% (n=75.282) | 92,9494% (n=75.282) | 0,0000 p.p. |
| EDTPC parcela dentro | 91,7761% (n=158.168) | 91,7761% (n=158.168) | 0,0000 p.p. |
| EP ETRPC / EDTPC | 0,5532 / 0,4029 | 0,5245 / 0,3900 | diferença de estimador de variância (Taylor vs. bootstrap), esperada |
| Kish ETRPC | 34.879 | 34.879 | 0 |

Arquivos: `outputs/auditoria/auditoria_ETRPC_EDTPC_2025.csv`, `comparacao_rendas_domiciliares_2025.csv`; script reproduzível: `audit_rendas_2025.R`; diagnóstico completo: `docs/AUDITORIA_RENDIMENTOS_DOMICILIARES.md`.

## 4. Definição auditada dos conceitos domiciliares (Etapa 4, itens 1–12)

Detalhamento integral por conceito em **`outputs/revisao_final/auditoria/rendimentos_domiciliares.csv`** (6 conceitos × 15 campos: fórmula exata, variável original, deflator, chave, numerador, denominador, menores de 14, zeros/ausentes, recorte 25–64, coberturas e parcelas). Síntese:

- **EDTPC** = VD5002 (rendimento domiciliar per capita **efetivo, oficial do IBGE**, inclui rendas não-trabalho) × deflator **CO2e**; `NA` fora de domicílios elegíveis (V2005 1–16). Distinta por construção da medida do projeto.
- **ETRPC** (construída) = por domicílio elegível: `sum(ETT dos moradores 14+) / total de moradores elegíveis` — ETT = VD4020×CO2e. Denominador inclui menores; numerador exige **todos** os adultos investigados (qualquer renda ausente → domicílio `NA`; **nunca** imputa zero ao não-observado).
- **HTRPC** = mesma construção com VD4019×CO2 (trabalho principal habitual); existe só no perfil monografia.
- Chave domiciliar: `Ano_Trimestre_UF_UPA_V1008_V1014` (não mistura domicílios); junções auditadas sem duplicação/perda (`parquet_YYYY.csv` com md5; testes de chaves).
- **Ordem correta preservada**: rendas domiciliares construídas sobre o conjunto pertinente de moradores **antes** do recorte analítico de 25–64, aplicado depois apenas nos domínios do perfil figuras (`04_process.R`).
- **Cobertura ponderada e não ponderada** por conceito/ano/perfil: `outputs/revisao_final/auditoria/cobertura_rendimentos.csv` (140 linhas). Exemplo 2025/figuras (n analisado com raça e renda positiva): ETP 146.768 · ETT 146.947 · ETF 151.388 · ETRPC 75.282 · EDTPC 158.168.

## 5. Diferenças entre versões — resumo

| Versão | ETRPC 2025 | Causa |
|---|---:|---|
| Pipeline antigo (bootstrap, referência) | 92,9494% | elegibilidade correta |
| 1ª versão do repo modular (pré-21/11) | 94,5389% | bug V2005 (texto vs. número) |
| Repo atual (Taylor, ajustado) | **92,9494%** | bug corrigido; coincide com a referência |

O mesmo padrão vale para EDTPC (94,3005% → 91,7761%) e HTRPC (96,4405% → 92,3661% no perfil monografia). ETP/ETT/ETF, puramente individuais, nunca foram afetados (verificação bit a bit contra o backup: diferença máxima = 0).

## 6. Declaração de mudanças

A única mudança com efeito sobre estimativas foi a correção do bug V2005, **registrada formalmente antes da implementação** (`docs/AUDITORIA_RENDIMENTOS_DOMICILIARES.md`, §1, 6, 7 e 9), validada isoladamente (seção 3) e só então aplicada ao processamento oficial (série 2012–2025 reprocessada em 21/11/2026; 49.700 estimativas; 100% com EP/IC95). Nenhuma outra mudança de cálculo foi feita. Ver também `docs/ALTERACOES_METODOLOGICAS.md`.
