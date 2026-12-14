# Decisões metodológicas e pontos que exigem atenção

## 1. Fontes e escopo

PDF `TCC_Autonomia_Intro_Ref_Methods(6).pdf`, cap. 3, páginas impressas 27–32, define: seleção anual 2012–2025, visitas A1/A5, medidas de renda, grupo racial, decomposição de Theil e linearização de Taylor. **Retificações do autor:** (i) a visita de **2022 é A1**, e não A5 como consta por erro de digitação no texto; (ii) a classificação racial analítica correta é **Brancos (branca + amarela), Negros (preta + parda), Indígenas (indígena)**, ainda pendente de inclusão no texto metodológico. O paper de Galor e Wainstock (NBER w34558) fornece a referência comparativa da decomposição e de figuras; não foi encontrada uma formulação explícita de Taylor para a PNAD nesse paper.

## 2. Pontos de contradição entre a monografia e a regra final de limpeza

O texto do PDF ainda diz que Theil T admite zero válido e descreve a construção domiciliar com renda habitual; versões anteriores fizeram `zero estrutural` e gráficos com renda efetiva. O projeto vem adotando como regra principal **zeros originais → NA** (registrados antes da conversão), **NA preservado**, uso da amostra estritamente positiva e ausência de imputação zero. Para obedecer à regra mais recente, o motor usa renda positiva também em T. Se a intenção for manter zero estrutural no T, a metodologia escrita e o universo de inferência precisam ser revistos, e essa nova decisão exige outra implementação.

Há distinção adicional entre faixa 14+ da metodologia e faixa 25–64 dos gráficos. Ambos os perfis são calculados e identificados, **com a mesma partição racial principal em três grupos**: `1+3 | 2+4 | 5`, conforme o código da replicação anterior e a decisão posterior do autor. Isto significa: **Brancos = brancos + amarelos**, **Negros = pretos + pardos**, **Indígenas = indígenas**. As cinco categorias oficiais (`1|2|3|4|5`) permanecem apenas como campo auxiliar para auditoria. A metodologia escrita ainda precisa receber essa regra.

## 3. Peso e esquema de variância

Variáveis `Estrato`, `UPA`, `V1032`: pesos expandidos, estratificação e conglomerados. `svydesign(..., nest=TRUE)` implementa aproximação com reposição no primeiro estágio. O novo motor NÃO usa os 200 pesos `V1032001:V1032200`, que pertencem a um estimador de variância por replicação, diferente de Taylor. Esses pesos podem ser usados apenas em exercício adicional de sensibilidade, claramente rotulado; não foram misturados nos ICs do capítulo.

A variância dos componentes depende das covariâncias conjuntas. Não se calcula `SE(dentro/T)` a partir de EPs separados sob independência. Os gradientes exatos do vetor de momentos fornecem a matriz G. Assim, `V(g(Theta)) ~= G * V(Theta) * G'`, com `V(Theta)` obtida pelo plano survey.

## 4. Perfis, deflator e cuidados domiciliares

Perfil `monografia`: **3 grupos raciais agregados**, trabalho individual para 14+, rendas domiciliares para moradores elegíveis; `HTRPC` habitual; não confundir domínio com partição. Perfil `figuras`: subconjunto 25–64 anos na força de trabalho, **os mesmos 3 grupos raciais agregados**, 5 conceitos de renda usados nas figuras.

Deflator: CO2 para VD4019 habitual; CO2e para VD4017, VD4020, VD4022, VD5002 efetivos. Preços médios de 2025, chave Ano×Trimestre×UF, com unicidade obrigatória. Constrói renda domiciliar usando renda já deflacionada dos adultos, preserva elegíveis menores no denominador e marca como NA se houver renda adulta desconhecida, sem atribuição zero.

## 5. Fontes conceituais e comparação

- Galor e Wainstock (2025), *Anatomy of US Inequality*, NBER Working Paper 34558: https://www.nber.org/papers/w34558
- `convey`, *Poverty and Inequality with Complex Survey Data*, capítulo sobre linearização baseada em função de influência: https://www.convey-r.org/2.1-linearization-based-variance-estimation.html
- *Theil index estimation by means of the influence function with an application to income surveys*, JRSS A (2025/26), https://doi.org/10.1093/jrsssa/qnaf143

## 6. Precauções antes de divulgar números

É indispensável validar a disponibilidade e significado de VD4017, VD4019, VD4020, VD4022 e VD5002 por ano/visita, assim como a qualidade dos deflatores oficiais e as categorias de VD4007/VD4011. Não foi possível verificar nem rodar os Parquets originais nesta entrega. Cabe ao pesquisador revisar os avisos de precisão, grupos ausentes, renda construída e eventuais falhas do plano de variância antes de interpretar os mapas.

## 7. Grupamentos ocupacionais da VD4011 (agregação analítica)

A decomposição por `ocupacao` (perfil figuras) usa três categorias ANALÍTICAS
formadas a partir dos grupamentos oficiais do IBGE: `Direção, profissões e
técnicos` (códigos 01–03), `Administração, serviços e operação` (04, 05, 08) e
`Agropecuária, ofícios e ocupações elementares` (06, 07, 09). Os códigos 10–11
permanecem fora. A agregação **não** é uma classificação oficial de
escolaridade, habilidades ou níveis de qualificação; serve apenas para
decompor a desigualdade racial dentro de cada grupamento ocupacional. A
rotulação anterior ("qualificação alta/média/baixa") foi definitivamente
abandonada por não representar o conteúdo das categorias.

## 8. Regra operacional de códigos textuais do Parquet (correção de 21/11/2026)

Códigos categóricos podem chegar do Parquet como texto com zero à esquerda
("01"–"19"). Comparações como `x %in% 1:16` descartam silenciosamente esses
registros — foi a origem do bug de elegibilidade domiciliar (V2005) que
restringiu ETRPC/EDTPC/HTRPC a uma subamostra seletiva e elevou
artificialmente as participações intragrupo (94,54%/94,30% em 2025, contra
92,95%/91,78% corretos). Desde a correção, `as_int_code()` (R/02_prepare.R)
converte V2005, V2007, V2010, VD3004, VD4001, VD4007 e V1022 antes de qualquer
comparação numérica (VD4011 já possuía conversão própria em `VD4011_cod`).
Nenhuma fórmula, universo, deflator ou partição racial foi alterada; a
validação isolada de 2025 reproduziu exatamente os pontuais da versão anterior
(ETRPC 92,9494%, n=75.282; EDTPC 91,7761%, n=158.168). Ver
`docs/AUDITORIA_RENDIMENTOS_DOMICILIARES.md`.
