# AUDITORIA FINAL DAS 14 FIGURAS — PNAD CONTÍNUA 2012–2025 (TCC 2026)

**Data:** 21/11/2026 (revisão final sobre os resultados reprocessados)
**Repositório:** `PNAD_Taylor_Repo` | **Pasta de trabalho da revisão:** `outputs/revisao_final/`
**Pressuposto:** resultados já corrigidos e validados do bug de V2005 (ver `docs/AUDITORIA_RENDIMENTOS_DOMICILIARES.md` e `docs/AUDITORIA_ETRPC_EDTPC_FINAL.md`).

---

## 1. Escopo e método

As 14 figuras são as 11 famílias (f01–f09, incluindo f04a/f04b, f05a/f05b e f06a/f06b) mais os 3 mapas f07. Todas as alterações de apresentação foram feitas **a partir dos CSVs já validados** (nenhuma reexecução de microdados para fins gráficos), conforme a Etapa 9. As verificações foram automatizadas em três camadas:

| Camada | Ferramenta | Saída |
|---|---|---|
| Valores dos gráficos idênticos aos CSVs | R (re-extração dos filtros de cada figura) | `auditoria/validacao_graficos.csv` — 15/15 OK, diferenças = 0 |
| Texto íntegro nos PDFs (títulos, notas, acentos) | `pdftools::pdf_text` + strings esperadas | `auditoria/inspecao_pdf_texto.csv` — 50/50 encontradas |
| Margens e truncamento nos PNGs (300 dpi) | Varredura de "tinta" via GDI+ (limiar 220, exclui o fundo de página `#EAF2F3` do `theme_stata`) | `auditoria/inspecao_png_margens.csv` — 15 arquivos, 0 suspeitas |

**Achado e correção durante a auditoria:** o caption dos mapas individuais foi detectado **truncado na margem direita** pelo teste de texto do PDF ("…partição incompleta em" sem o restante). Corrigido com pré-quebra (`strwrap`, largura 95) em `R/05_plots.R` e figuras regeneradas — reprovado antes, aprovado depois. Esse é exatamente o tipo de falha que a Etapa 6 exige reprovar.

## 2. Tabela-resumo das 14 figuras

| Figura | Problema identificado | Classificação | Alteração realizada | Impacto numérico | Testes | Situação |
|---|---|---|---|---|---|---|
| `f01_conceitos` | Nenhum novo; verificação dos cinco conceitos e de ETRPC/EDTPC contra a Etapa 4 | — | Nenhuma (dados conferidos) | Não | validação OK; PDF 3/3 strings | Corrigida (mantida) |
| `f02_trajetorias` | Faltava informar que os IC95% são intervalos pontuais, não testes de tendência; risco de leitura causal perto da troca de visita | Visual/metodológica (leitura) | Caption: "IC95% pontuais … não são testes de tendência"; faixa cinza da 5ª visita mantida exclusivamente em 2020–2021; sem suavização | Não | validação OK; PDF 3/3 | Corrigida |
| `f03_cinco_series` | Séries com cores próximas (ETT/ETP; ETF/ETRPC) difíceis de distinguir; nota do eixo ampliado ausente | Visual | Tipos de linha (solid/longdash/dotdash/dashed/twodash) + símbolos (●▲■◆○) por conceito, mantendo cores; nota "eixo percentual ampliado … sem suavização" | Não | validação OK; PDF 2/2 | Corrigida |
| `f04a_escolaridade` | Nenhum novo; categorias e IC conferidos com CSV | — | Nenhuma (dados conferidos) | Não | validação OK; PDF 2/2 | Corrigida (mantida) |
| `f04b_qualificacao → f04b_grupamentos_ocupacionais` | Subtítulo excedia a margem direita; painéis em uma linha; nota ausente; nome de arquivo com terminologia antiga | Visual + metodológica (nomenclatura) | Título "Grupamentos ocupacionais — ETT, 2025"; subtítulo conciso exigido; nota inferior "Nota: três agrupamentos analíticos dos grupamentos oficiais do IBGE."; painéis quebrados em duas linhas (`strwrap(24)`); **nome principal `f04b_grupamentos_ocupacionais`** com `f04b_qualificacao` preservado como alias; sem "alta/média/baixa qualificação"; códigos VD4011 e estimativas intactos | Não | validação OK (2 arquivos); PDF 10/10; integridade exige ambos os nomes | Corrigida |
| `f05a_sexo` | Nenhum novo; subtítulo já explica decomposição racial dentro de cada categoria | — | Nenhuma | Não | validação OK; PDF 3/3 | Corrigida (mantida) |
| `f05b_faixa_etaria` | Verificação das quatro faixas; (observação: o hífen "25-34" é renderizado pelo dispositivo PDF como sinal de menos tipográfico "25−34" — cosmético, ver pendência 3) | — | Nenhuma | Não | validação OK; PDF 2/2 | Corrigida (mantida) |
| `f06a_posicao` | Acento ausente em "Autonomos e empregadores" (rotulação do dado, dos CSVs e do eixo) | Visual (rotulação de dados) | Rótulo corrigido em `R/02_prepare.R` + patch textual em 54 CSVs (2.070 linhas da coluna `painel`, valores numéricos intocados); cobertura VD4007 documentada (seção 3.5) | Não | validação OK; PDF 3/3 (inclui "Autônomos e empregadores"); teste de integridade do rótulo | Corrigida |
| `f06b_area` | Nenhum novo; urbana/rural com IC mantidos | — | Nenhuma | Não | validação OK; PDF 3/3 | Corrigida (mantida) |
| `f07_mapa_2012` | Subtítulo longo/truncado; excesso de espaço em branco; legenda grande; "ate 92%" sem acento; sem nota de cobertura racial; **caption detectado cortado na margem** | Visual + transparência | Dimensões 6,9×6,35 pol + margem direita; legendas compactas; subtítulo curto; classes "Até 92%…98% ou mais"; caption pré-quebrado com nota de partição incompleta (PI/2012) e esclarecimento "participação intragrupo, não o nível do Theil" | Não | PDF 4/4; margens PNG OK; bins sem lacunas | Corrigida |
| `f07_mapa_2025` | Idem (sem partição incompleta neste ano) | Visual + transparência | Idem; nota "partição racial completa nas 27 UFs" | Não | PDF 3/3; margens PNG OK | Corrigida |
| `f07_mapas_2012_2025` | Mesmos problemas no comparativo | Visual | Idem; 2012 e 2025 lado a lado com a **mesma malha (2022), cores, cortes e legenda única**; nota cobre ambos os anos | Não | PDF 4/4; margens PNG OK | Corrigida |
| `f08_uf_incerteza` | Linha do Brasil sem identificação explícita; ordenação podendo ser lida como ranking | Visual | Rótulo junto à linha: **"Brasil: 93,38%"** (valor exato do CSV `93,37716...`, vírgula pt-BR); nota "Ordenação descritiva; diferenças não testadas"; IC não truncados; 27 UFs | Não | validação OK; PDF 3/3 (rótulo confere contra CSV) | Corrigida |
| `f09_theil_l` | Legenda "T"/"L" pouco explícita; sem explicitar amostra comum e sensibilidade distinta | Visual | Legenda "Theil T"/"Theil L"; caption "T e L usam a mesma amostra positiva de cada conceito; sensibilidades distributivas distintas"; rendas estritamente positivas sem constantes no logaritmo (sem `log(pmax(y,1))`) | Não | validação OK; PDF 4/4 | Corrigida |

Nenhuma alteração foi feita para "melhorar a aparência" de estimativas: cores padrão (entre cinza / dentro vermelho / total azul), `theme_stata()`, eixo de Theil começando em zero nas barras e escalas ampliadas só nas participações — tudo preservado. Rótulos percentuais usam vírgula decimal ("92,95%") e duas casas.

## 3. Verificações transversais

### 3.1 Inferência (Etapa 2)

- Configuração vigente confirmada: **`survey.lonely.psu = "adjust"`** (`config/config.R:20`) — não substituída por versão antiga.
- `survey.adjust.domain.lonely` permanece `FALSE`. Dados novos (`estratos_upas_por_ano.csv`, `estratos_desenho_dominio_2025.csv`):
  - Estratos **originalmente unitários** (alvos do `adjust`): 2012: 1; 2021: 4; 2023: 1; 2024: 1; **2025: 6** (dentre 819 estratos / 12.699 UPAs);
  - Estratos que se tornam unitários **apenas dentro do subpopulação** (figuras/ETT 2025): **0** — a linearização de Taylor do projeto usa o desenho completo com momentos zerados fora do domínio, portanto UPAs fora do domínio contribuem com variância e nenhum estrato "domain-lonely" surge. Não há justificativa estatística para alterar o tratamento; nada foi alterado para "ganhar" intervalos.
- **100% das 49.700 estimativas** possuem EP e IC95% (`auditoria_inferencia.csv`; `diagnostico_ep_ausente.csv` vazio); IC normal 95% (crit. 1,95996398454005) verificado ponto a ponto; nenhum truncamento em [0,100]; pontuais válidos jamais suprimidos por CV alto.
- Identidade aditiva (`total = dentro + entre`) e soma das parcelas = 100% verificadas em todas as linhas (teste de integridade, tolerâncias explícitas).
- Sensibilidade prévia `adjust × average` (2025): 3.550 estimativas pontuais idênticas (tolerância 1e-8) — controle aprovado (`outputs/sensibilidade_lonely/`).
- Pesos: de renda na decomposição intragrupo de Theil T e populacionais em Theil L (`R/03_theil_taylor.R`), mesmos indivíduos por par T/L (mesca máscara de rendas positivas), gradientes analíticos intactos (testes sintéticos), matriz conjunta de covariâncias dos totais na linearização — nenhum desses pontos foi alterado nesta revisão.

### 3.2 Universos, visitas e classificação racial (Etapa 3)

- **Visitas:** A5 **apenas** em 2020–2021; A1 em 2012–2019 e 2022–2025 (`config/config.R:10`; asserts nos testes sintéticos; a figura f02 só destaca 2020–2021).
- **Raça:** 3 grupos exclusivos — Brancos (V2010 1+3), Negros (2+4), Indígenas (5) — em ambos os perfis; as 5 categorias do IBGE permanecem apenas como auxiliar (`raca5`) e para auditoria. Cobertura por domínio registrada nas colunas `n_grupos`/`grupos_presentes`.
- **Perfis:** `monografia` (trabalho 14+; domiciliar = moradores de domicílios elegíveis) e `figuras` (25–64 anos na força de trabalho) — sinalizados na coluna `perfil` de todos os CSVs e nos subtítulos das figuras. O recorte 25–64 é aplicado apenas na etapa de domínios (`04_process.R`); **as rendas domiciliares são construídas antes do recorte** (`02_prepare.R:118-138`).
- **Zeros e ausentes:** zeros originais auditados (`zeros_*.csv`) e recodificados para `NA`; ausências preservadas sem imputação de zero; índices calculados somente sobre rendas estritamente positivas; nenhuma constante somada e nenhum `log(pmax(y,1))` (Theil L usa `log(y)` das positivas); perdas amostrais explícitas (`n_sem_renda_positiva`, `n_sem_grupo`).

### 3.3 ETRPC e EDTPC (Etapa 4) — resumo

Divergência histórica (94,54/94,30% vs. 92,95/91,78%) **explicada e encerrada**: bug de tipagem de V2005 no parquet (texto "01"–"19" comparado como número). Corrigido, validado isoladamente contra o processamento antigo (coincidência exata: ETRPC 92,9494%, n=75.282; EDTPC 91,7761%, n=158.168) e reprocessado oficialmente. Detalhe completo em `docs/AUDITORIA_ETRPC_EDTPC_FINAL.md`. Os valores atuais (ETP 93,28 / ETT 93,38 / ETF 93,09 / ETRPC 92,95 / EDTPC 91,78) são as referências presentes na f01 e em todos os CSVs.

### 3.4 Mapas — cobertura racial obrigatória

`cobertura_racial_mapas.csv` (54 linhas = 27 UFs × 2 anos): a única partição incompleta é **Piauí/2012** (apenas Brancos e Negros com ETT positiva na amostra do domínio; parcela dentro 98,73%). A condição relatada na versão anterior **permanece** — é fato amostral, não defeito de código. Procedimento adotado, conforme exigido: estimativa pontual preservada (matematicamente válida), limitação registrada no caption dos três mapas e na tabela complementar; **nenhuma categoria ausente foi transformada em participação zero**; os mapas deixam explícito que a cor representa participação intragrupo, não o nível do Theil, e que cores não são testes de significância.
Classes preservadas sem lacunas/sobreposições: (-Inf,92], (92,94], (94,96], (96,98], (98,Inf] com rótulos "Até 92%", "92–94%", "94–96%", "96–98%", "98% ou mais" (acentuação corrigida).

### 3.5 Posição na ocupação (VD4007) — cobertura

Segundo o dicionário oficial do IBGE (*Definição das variáveis derivadas da PNAD Contínua*, p. 40 —
<https://ftp.ibge.gov.br/Trabalho_e_Rendimento/Pesquisa_Nacional_por_Amostra_de_Domicilios_continua/Trimestral/Microdados/Documentacao/Definicao_variaveis_derivadas_PNADC_20200211.pdf>),
a VD4007 (posição na ocupação) possui **quatro códigos** — não confundir com VD4008/VD4009, que possuem classificações diferentes:

| Código VD4007 | Categoria correta | Observações, 2025 |
|---|---|---:|
| 1 | Empregado, inclusive trabalhador doméstico | 99.183 |
| 2 | Empregador | 7.111 |
| 3 | Conta própria | 40.636 |
| 4 | Trabalhador familiar auxiliar | 17 |
| **Total** | | **146.947** |

Números conferidos em `outputs/revisao_final/auditoria/cobertura_posicao_vd4007_2025.csv` (universo figuras/ETT de 2025; coincide exatamente com o consolidado oficial). A figura F06a utiliza duas **agregações analíticas** dessa variável (imutáveis nesta revisão):

- **Grupo 1 — "Assalariados"**: código 1 — empregados, **incluindo trabalhadores domésticos** (99.183).
- **Grupo 2 — "Autônomos e empregadores"**: códigos 2 e 3 — **empregadores e trabalhadores por conta própria** (7.111 + 40.636 = 47.747).

O código 4 (trabalhador familiar auxiliar; 17 observações) fica fora dessas agregações. Os dois grupos somam **146.930** observações — aproximadamente **99,99%** das 146.947 do universo considerado, em termos não ponderados. Os 17 registros excluídos **não constituem erro de processamento**: correspondem a uma categoria derivada que simplesmente não integra os domínios de posição definidos.

**Registro de correção documental (21/11/2026):** a versão anterior desta seção interpretou incorretamente os códigos da VD4007 como "1=Empregado; 2=Trabalhador doméstico; 3=Conta própria; 4=Militar/estatutário; 5=Empregador; 6=Trabalhador familiar", concluindo equivocadamente que "empregadores não aparecem no parquet". A contagem por código sempre esteve correta — apenas os rótulos dessa interpretação estavam errados — e a correção é **exclusivamente documental**: nada foi recalculado, reprocessado ou replotado. O CSV `cobertura_posicao_vd4007_2025.csv` permanece intocado por decisão de preservação dos artefatos auditados: sua coluna `n_amostral` é a evidência válida, ao passo que sua coluna `descricao_ibge` reflete a interpretação superada e deve ser lida com a tabela correta acima. Com o dicionário correto, o rótulo "Autônomos e empregadores" (códigos 2 e 3) é aderente à definição oficial — ver pendência 2.

## 4. Inspeção visual e prévia (Etapa 6)

- `previa/painel_previa_14_figuras.png` — painel com as 14 miniaturas para revisão conjunta.
- `comparacoes/` — snapshot **antes** (14 PNGs da versão anterior à revisão) e **depois**, com 7 pares lado a lado (f03, f04b, f06a, f07 ×2, f08, f09).
- PDF vetorial + PNG 300 dpi entregues em `outputs/figuras/{PDF,PNG,SVG}` e `outputs/mapas/{PDF,PNG,SVG}`, replicados em `revisao_final/figuras` e `revisao_final/mapas`.
- Legibilidade A4: miniaturas a 620 px conferidas no painel; recomenda-se revisão humana final (o autômato garante integridade de texto/margens, não julgamento estético).

## 5. Correspondência gráficos × CSVs (Etapa 7)

`validacao_graficos.csv`: para cada figura — arquivo de dados (`decomposicoes_todos_anos.csv`), filtros aplicados (expressão exata), nº de observações, diferenças vs. CSV (= 0), pontos com/sem IC95, e **frescor** (mtime da figura > mtime do CSV — impede reuso de gráficos pré-correção). 15/15 OK; 0 pontos sem IC95; único número "roteiro" da f08 ("Brasil: 93,38%") é lido do CSV em execução.

## 6. Testes executados (Etapa 9)

```
Rscript tests\run_synthetic_tests.R       # APROVADO: chaves deflator, formulas, identidades, gradientes, survey, visitas, as_int_code, raca
Rscript tests\test_prepare_eligibilidade.R # APROVADO: elegibilidade numerica/textual, cobertura VD4011 01-11
Rscript tests\test_diagnostics.R           # APROVADO: relatorio EP/IC e CSVs
Rscript tests\test_outputs_integridade.R   # APROVADO: identidades, EP×IC, anos, consolidado=anuais, rotulos, 12 figuras + 3 mapas
```

Avisos registrados em `outputs/revisao_final/auditoria/avisos_parte_a.log`.

## 7. Arquivos modificados e não modificados

**Modificados (todos com efeito apenas textual/visual; zero impacto numérico):**
- `R/02_prepare.R` — rótulo "Autônomos e empregadores" (+comentário de cobertura VD4007);
- `R/05_plots.R` — notas/captions f02/f03/f08/f09, f04b (subtítulo, nota, 2 linhas, nome principal + alias), vírgula decimal nos rótulos, mapas (classes acentuadas, dims, legenda, captions pré-quebrados com cobertura racial);
- `tests/run_synthetic_tests.R` — bootstrap para execução isolada (inerte dentro do `run.R`);
- `tests/test_outputs_integridade.R` — exige `f04b_grupamentos_ocupacionais` (+alias), `f07_mapas_2012_2025` e rótulos de posição acentuados;
- `README.md` — apontamento para esta revisão;
- 54 CSVs de `outputs/` — patch **textual** do rótulo de posição na coluna `painel` (2.070 linhas; valores, EPs e ICs intactos).

**Não modificados:** `run.R`, `replot.R`, `config/config.R` (`lonely_psu="adjust"` intacto), `R/00_utility.R`, `R/01_load_data.R`, `R/03_theil_taylor.R` (fórmulas, pesos, gradientes, linearização), `R/04_process.R`, `R/06_diagnostics.R`, `audit_rendas_2025.R`, e **todos os valores numéricos** das tabelas (`decomposicoes_*`, `grupos_*`) — prova: ETP/ETT/ETF bit a bit idênticos ao processamento validado (rodada anterior: max. dif. = 0; nesta rodada nenhum código de estimação foi tocado).

**Backups:** `_backup_revisao_final_2026-11-21/` (integral, pré-revisão) e `_backup_revisao_final_2026-11-21/outputs_pos_reprocessamento_21-11/` (110 CSVs imediatamente antes do patch de rótulo).

## 8. Pendências

1. **LaTeX da monografia fora do repositório** — atualizar manualmente no documento oficial: visita em 2022 (A1, correção de digitação), raça em 3 grupos, regras de zeros/ausentes, distinção de perfis, os três agrupamentos ocupacionais, o tratamento `adjust`, e as definições/limitações da renda domiciliar construída. Não citar Gini/Atkinson/Palma como resultados (não estimados). Os `.tex` legados gerados por pipelines antigos (ex.: `replicacao_paper.tex`, linhas 283/357/431/505/579) usam terminologia antiga e não são o documento da monografia.
2. **Rotulação de VD4007 — RESOLVIDA (correção documental, ver §3.5).** A suspeita anterior de inadequação do rótulo "Autônomos e empregadores" decorreu de leitura incorreta dos códigos da VD4007. Pelo dicionário oficial (1 = Empregado, inclusive trabalhador doméstico; 2 = Empregador; 3 = Conta própria; 4 = Trabalhador familiar auxiliar), o mapeamento vigente (1 → "Assalariados"; 2:3 → "Autônomos e empregadores") está **correto e não requer renomeação**. Nenhum rótulo de figura ou CSV foi alterado nesta correção documental; o ajuste posterior de rótulos da F06a, se algum dia requerido, será tratado como tarefa separada.
3. **Hífen das faixas etárias** — o dispositivo PDF renderiza o hífen ASCII como sinal de menos ("25−34 anos"); cosmético, tipografia aceitável.
4. **geobr em rede corporativa** — o download da malha com `%TEMP%` em caminho curto falha ("Windows error 3"); work-around documentado (`INSTRUCOES_REPRODUCAO.md`): fixar TMP longo ou usar `config$map_local` com a malha em cache.
5. **Revisão visual humana final** recomendada no painel de prévia (o autômato não julga estética).
6. **Partição de PI/2012** — fato amostral (2 grupos raciais); já registrado nos mapas; jamais "resolver" imputando zero.

## 9. Critérios de aprovação

| # | Critério | Status |
|---|---|---|
| 1 | 14 figuras verificadas individualmente | OK (tabela §2 + CSVs) |
| 2 | Nenhum título/subtítulo cortado | OK (PDF 50/50; PNG 0 suspeitas; o único corte encontrado foi corrigido) |
| 3 | Cores e formatação padronizadas | OK (cinza/vermelho/azul; theme_stata; 2 casas; vírgula decimal) |
| 4 | Valores idênticos aos CSVs | OK (15/15, diferenças 0) |
| 5 | IC95% corretamente identificados | OK (100% presentes; Taylor; não truncados) |
| 6 | Grupamentos ≠ níveis de qualificação | OK (títulos/rotulagem finais; termo antigo ausente dos CSVs) |
| 7 | Cobertura racial transparente nos mapas | OK (nota PI/2012 nos 3 mapas + CSV) |
| 8 | Diferenças ETRPC/EDTPC auditadas | OK (causa única V2005; validação exata) |
| 9 | Decisões metodológicas vigentes preservadas | OK (adjust, A5 2020–21, raça 3 grupos, zeros→NA, Galor-Wainstock separado da inferência) |
| 10 | Pendências explicitadas | OK (§8) |

## 10. Comandos de reprodução

Ver `docs/INSTRUCOES_REPRODUCAO.md` (figuras a partir dos CSVs; processamento completo da PNAD; testes; scripts de auditoria preservados em `outputs/revisao_final/scripts/`).
