# Anatomia da Desigualdade Brasileira — PNAD Contínua 2012–2025

Código e resultados da monografia **"Anatomia da Desigualdade Brasileira"**
(Luiz Mario Andrade Gomes da Silva; orientador Carlos Alberto Ramos; UnB/FACE,
Departamento de Economia, 2026), que adapta ao Brasil a abordagem de
**Galor & Wainstock (2025, NBER w34558)**, decompondo a desigualdade de renda —
medida pelos índices de **Theil T e Theil L** — em componentes **entre** e
**dentro** dos grupos raciais, com inferência por **linearização de Taylor**,
respeitando o desenho amostral complexo da PNAD Contínua (estratos, UPAs e pesos).

> **Resultado central (2025, pessoas de 25–64 anos na força de trabalho, renda
> efetiva de todos os trabalhos estritamente positiva):** 93,38% do Theil T é
> desigualdade **dentro** dos grupos raciais (IC95%: 92,73–94,02), enquanto o
> rendimento médio dos negros é 40,66% inferior ao dos brancos.

O repositório é integralmente **descritivo**: nenhuma interpretação causal é
atribuída aos componentes da decomposição.

---

## Sumário

- [Estrutura do repositório](#estrutura-do-repositório)
- [Metodologia](#metodologia)
  - [Base de dados e desenho amostral](#1-base-de-dados-e-desenho-amostral)
  - [Conceitos de renda, deflação e elegibilidade](#2-conceitos-de-renda-deflação-e-elegibilidade)
  - [População de referência, grupos raciais e domínios](#3-população-de-referência-grupos-raciais-e-domínios)
  - [Índices de Theil ponderados](#4-índices-de-theil-ponderados)
  - [Decomposição aditiva da desigualdade racial](#5-decomposição-aditiva-da-desigualdade-racial)
  - [Representação dos índices por totais ponderados](#6-representação-dos-índices-por-totais-ponderados)
  - [Inferência por linearização de Taylor](#7-inferência-por-linearização-de-taylor)
  - [Auditoria, consistência numérica e precisão](#8-auditoria-consistência-numérica-e-precisão)
- [Como reproduzir](#como-reproduzir)
- [Resultados incluídos](#resultados-incluídos)
- [Limitações](#limitações)
- [Citação](#citação)
- [Licença](#licença)

---

## Estrutura do repositório

```text
anatomia-desigualdade-pnad/
├── construir_bases.R          # Etapa 1: ZIP oficial -> TXT -> Parquet nominal (+ auditorias)
├── run.R                      # Etapas 2-4: tratamento, Theil T/L, Taylor, tabelas e figuras
├── parcelas_intragrupo.R      # Figuras f10: parcela do componente "dentro" por grupo racial
├── replot.R                   # Regera figuras a partir dos CSVs (sem reprocessar Parquets)
├── run_sensibilidade_lonely.R # Sensibilidade adjust x average (estratos com UPA única)
├── audit_rendas_2025.R        # Auditoria isolada ETRPC/EDTPC/HTRPC (bug V2005)
├── diagnostico_rapido.R       # Diagnóstico de EPs ausentes a partir dos CSVs
├── diagnostico_desenho_2025.R # UPAs por estrato e comparação de variância (2025)
├── instalar_pacotes.R         # Dependências explícitas (nada instala sozinho)
├── baixar_microdados.R        # Download opcional dos 14 ZIPs do FTP do IBGE
├── config/config.R            # Única configuração de execução
├── R/                         # Motor: 00_utility ... 06_diagnostics
│   ├── construir_bases/       # Módulos da Etapa 1 (fontes, ZIP->TXT, Parquet, auditoria)
│   └── auditoria_amostral/    # Auditoria amostral (pacote auditoria_etapa1 + perdas)
├── tests/                     # Testes sintéticos e de integridade (R e Python)
├── docs/                      # Decisões metodológicas, fórmulas de Taylor, auditorias
├── dados/                     # Deflatores, inputs e dicionários versionados
├── resultados/                # Resultados congelados utilizados na monografia
└── outputs/                   # Saídas de novas execuções — não versionadas
```

---

## Metodologia

A metodologia segue o Capítulo 3 (pp. 35–45) e o Apêndice A (pp. 73–84)
da monografia.

A estratégia empírica adapta Galor e Wainstock (2025) ao contexto brasileiro,
utilizando os índices de entropia generalizada de Theil T e Theil L para
distinguir a desigualdade **dentro dos grupos raciais** daquela associada
às diferenças **entre suas rendas médias**.

A estimação incorpora os pesos individuais de expansão e a inferência
estatística considera explicitamente o desenho amostral complexo da
PNAD Contínua, mediante linearização de Taylor.

### 1. Base de dados e desenho amostral

Utilizam-se os microdados anuais por visita da Pesquisa Nacional por
Amostra de Domicílios Contínua (PNAD Contínua), produzida pelo Instituto
Brasileiro de Geografia e Estatística (IBGE), abrangendo 14 cortes anuais
entre 2012 e 2025.

A seleção dos arquivos anuais segue uma política fixa:

| Período | Visita utilizada |
|---|---|
| 2012–2019 | Primeira visita (A1) |
| 2020–2021 | Quinta visita (A5) |
| 2022–2025 | Primeira visita (A1) |

Não há substituição automática por visitas alternativas.

Em 2022, a escolha da primeira visita constitui uma decisão específica
deste estudo, uma vez que a divulgação oficial de rendimentos de todas
as fontes do IBGE utilizou a quinta visita.

As mudanças de visita e das condições de coleta durante a pandemia
exigem cautela na interpretação das comparações temporais.

#### 1.1. Desenho amostral complexo

A PNAD Contínua utiliza estratificação e amostragem por conglomerados
em dois estágios:

1. Seleção das Unidades Primárias de Amostragem (UPAs).
2. Seleção dos domicílios no interior das UPAs.

Os pesos finais incorporam expansão, ajustes por não resposta e
calibração populacional.

| Variável | Significado | Função |
|---|---|---|
| `Estrato` | Estrato amostral | Estratificação da variância |
| `UPA` | Unidade Primária de Amostragem | Identificação dos conglomerados |
| `V1032` | Peso final anual | Expansão populacional |
| `Ano` | Ano de referência | Identificação temporal |
| `Trimestre` | Trimestre de referência | Identificação temporal e deflação |
| `UF` | Unidade da Federação | Identificação territorial |
| `V1008` | Número de seleção do domicílio | Identificação domiciliar |
| `V1014` | Painel | Identificação do painel de rotação |
| `V2003` | Número de ordem do morador | Identificação individual |

A unidade distributiva é a **pessoa**, inclusive quando se utilizam
conceitos de rendimento domiciliar per capita.

A construção das medidas domiciliares antecede a aplicação dos filtros
individuais por idade, condição na força de trabalho ou características
sociodemográficas.

A construção das bases mantém os rendimentos nominais em formato Parquet
e registra as auditorias de origem.

---

### 2. Conceitos de renda, deflação e elegibilidade

#### 2.1. Conceitos de rendimento

São analisados cinco conceitos principais de rendimento efetivo e um
conceito adicional de rendimento habitual no perfil ampliado.

| Sigla | Conceito | Variável de origem |
|---|---|---|
| ETP | Rendimento efetivo do trabalho principal | `VD4017` |
| ETT | Rendimento efetivo de todos os trabalhos | `VD4020` |
| ETF | Rendimento efetivo de todas as fontes | `VD4022` |
| ETRPC | Rendimento efetivo do trabalho domiciliar per capita | Construído a partir de `VD4020` |
| EDTPC | Rendimento efetivo domiciliar per capita de todas as fontes | `VD5002` |
| HTRPC | Rendimento habitual do trabalho domiciliar per capita | Construído a partir de `VD4019` |

A ETT constitui a referência dos principais recortes nacionais e
territoriais.

A ETRPC e a HTRPC são construções analíticas deste estudo e não devem ser
confundidas com o rendimento domiciliar per capita oficial fornecido
pelo IBGE.

#### 2.2. Deflacionamento dos rendimentos

Todos os rendimentos monetários são atualizados para preços médios
de 2025, utilizando os fatores oficiais de deflacionamento do IBGE.

Seja:

- $`r_i^{(k)}`$: rendimento nominal da pessoa $`i`$, segundo o conceito $`k`$;
- $`y_i^{(k)}`$: rendimento real da pessoa $`i`$, segundo o conceito $`k`$;
- $`a`$: ano de referência;
- $`t`$: trimestre de referência;
- $`u`$: Unidade da Federação;
- $`d_{atu}^{(k)}`$: fator oficial de atualização monetária.

O rendimento real é definido pela Equação 3.1 da monografia:

```math
y_i^{(k)}
=
d_{atu}^{(k)}r_i^{(k)}
```

O fator de deflacionamento depende da natureza do rendimento:

```math
d_{atu}^{(k)}
=
\begin{cases}
\mathrm{CO2e}_{atu},
& \text{rendimentos efetivos},\\
\mathrm{CO2}_{atu},
& \text{rendimentos habituais}.
\end{cases}
```

Os fatores são obtidos do arquivo oficial:

`deflator_PNADC_2025.xls`

A associação ocorre pela chave:

`Ano × Trimestre × UF`

As regras de processamento são:

- Aplicação do deflator uma única vez.
- Utilização exclusiva dos fatores oficiais.
- Proibição de substituir fatores ausentes por 1.
- Rejeição de bases previamente deflacionadas.
- Preservação das bases nominais originais.

Os índices de Theil são invariantes à multiplicação de todos os
rendimentos por uma mesma constante positiva:

```math
T(cy_1,\ldots,cy_n)=T(y_1,\ldots,y_n),
\qquad c>0
```

```math
L(cy_1,\ldots,cy_n)=L(y_1,\ldots,y_n),
\qquad c>0
```

Entretanto, fatores distintos por ano, trimestre e UF podem modificar
os rendimentos relativos e, consequentemente, os índices de desigualdade.

A atualização monetária não representa uma equalização espacial do
custo de vida ou do poder de compra entre localidades.

#### 2.3. Tratamento de rendimentos nulos, ausentes e inválidos

Antes de qualquer transformação, identificam-se e contabilizam-se
separadamente os rendimentos originalmente iguais a zero e os valores
já ausentes nos microdados.

Os indicadores de auditoria são armazenados nas variáveis:

`flag_zero_original_*`

Para as variáveis monetárias em reais, identificadas no dicionário
oficial, aplica-se a seguinte transformação:

```math
\widetilde{r}_i^{(k)}
=
\begin{cases}
r_i^{(k)},
& r_i^{(k)}>0 \text{ e finito},\\
\mathrm{NA},
& \text{caso contrário}.
\end{cases}
```

Consequentemente:

- Rendimentos originalmente iguais a zero são recodificados para `NA`.
- Rendimentos negativos são recodificados para `NA`.
- Rendimentos não finitos são recodificados para `NA`.
- Rendimentos originalmente ausentes permanecem ausentes.
- Nenhum rendimento é imputado como zero.
- Nenhuma soma estrita utiliza `na.rm = TRUE`.

Todos os cálculos distributivos utilizam exclusivamente rendimentos
estritamente positivos, finitos e associados a uma classificação
racial válida.

A delimitação do universo analítico pode ser representada por:

```math
\mathcal{A}_{k,a,d}
=
\left\lbrace
i:
y_i^{(k)}>0,\;
y_i^{(k)}\text{ finito},\;
g_i\in\mathcal{G},\;
i\in d
\right\rbrace
```

em que:

- $`\mathcal{A}_{k,a,d}`$ é a amostra elegível para o conceito $`k`$,
  no ano $`a`$ e domínio $`d`$;
- $`\mathcal{G}`$ é o conjunto de grupos raciais válidos;
- $`g_i`$ identifica o grupo racial da pessoa $`i`$;
- $`d`$ identifica o domínio de análise.

Os critérios adicionais de cada perfil são aplicados sobre esse universo.

As perdas de elegibilidade são auditadas por ano, conceito de rendimento,
domínio e, quando possível, grupo racial.

Essa política constitui uma escolha metodológica específica da
monografia, não uma recomendação geral para qualquer investigação
sobre desigualdade de renda.

#### 2.4. Construção da renda domiciliar do trabalho per capita

Seja $`E_d`$ o conjunto de moradores elegíveis do domicílio $`d`$, conforme
a condição no domicílio identificada pela variável `V2005`.

São considerados elegíveis os códigos de 1 a 16, excluindo-se pensionistas,
empregados domésticos residentes e parentes desses empregados.

Define-se o subconjunto dos moradores elegíveis com 14 anos ou mais:

```math
A_d
=
\left\lbrace
j\in E_d:
\mathrm{idade}_j\geq14
\right\rbrace
```

O rendimento efetivo do trabalho domiciliar per capita (ETRPC) é
definido pela Equação 3.2 da monografia:

```math
y_d^{\mathrm{ETRPC}}
=
\frac{
\displaystyle\sum_{j\in A_d}
y_j^{\mathrm{ETT}}
}{
\lvert E_d\rvert}
```

em que:

- $`y_d^{\mathrm{ETRPC}}`$ é a renda efetiva do trabalho domiciliar
  per capita;
- $`y_j^{\mathrm{ETT}}`$ é a renda efetiva real de todos os trabalhos
  do morador $`j`$;
- $`\lvert E_d\rvert`$ é o número total de moradores elegíveis do domicílio;
- $`A_d`$ é o conjunto de moradores elegíveis com 14 anos ou mais.

Analogamente, a versão habitual é definida por:

```math
y_d^{\mathrm{HTRPC}}
=
\frac{
\displaystyle\sum_{j\in A_d}
y_j^{\mathrm{VD4019}}
}{
\lvert E_d\rvert}
```

A construção dessas medidas exige simultaneamente:

1. Idade conhecida para todos os moradores elegíveis.
2. Existência de pelo menos um morador com 14 anos ou mais.
3. Rendimento correspondente observado para todos os moradores
   elegíveis com 14 anos ou mais.
4. Rendimentos estritamente positivos e finitos para todos os
   integrantes de $`A_d`$.

Formalmente, para a ETRPC:

```math
y_d^{\mathrm{ETRPC}}
=
\begin{cases}
\displaystyle
\frac{\sum_{j\in A_d}y_j^{\mathrm{ETT}}}{|E_d|},
& \text{se todas as condições de elegibilidade forem satisfeitas},\\
\mathrm{NA},
& \text{caso contrário}.
\end{cases}
```

A HTRPC segue a mesma regra, substituindo-se a renda efetiva pela
renda habitual.

Se qualquer condição não for atendida, a medida correspondente
permanece ausente para todos os moradores do domicílio.

Os menores de 14 anos participam do denominador, mas não recebem
rendimento zero imputado no numerador.

A renda domiciliar per capita é atribuída a cada morador elegível:

```math
y_i^{\mathrm{ETRPC}}
=
y_d^{\mathrm{ETRPC}},
\qquad i\in E_d
```

Cada pessoa integra posteriormente a distribuição com seu próprio
peso amostral e sua própria classificação racial.

Essa construção não pressupõe que cada morador receba individualmente
o rendimento domiciliar que lhe foi atribuído.

A exigência de rendimento positivo para todos os moradores elegíveis
com 14 anos ou mais torna a ETRPC particularmente restritiva. Por
exemplo, domicílios com um único provedor e outros moradores adultos
sem renda observada do trabalho são excluídos.

Consequentemente, a composição da amostra da ETRPC pode diferir
substancialmente daquela dos demais conceitos de rendimento.

---

### 3. População de referência, grupos raciais e domínios

#### 3.1. Perfis de análise

O repositório distingue dois perfis analíticos.

| Perfil | Universo de referência |
|---|---|
| `figuras` | Pessoas de 25 a 64 anos integrantes da força de trabalho, com renda positiva e classificação racial válida |
| `monografia` | Pessoas de 14 anos ou mais para rendas individuais e moradores elegíveis de todas as idades para rendas domiciliares |

O perfil `figuras` constitui o universo principal dos resultados
apresentados nas Figuras 4.1–4.15 da monografia.

A condição na força de trabalho é identificada por:

`VD4001 = 1`

Esse perfil utiliza os cinco conceitos de rendimento efetivo e constitui
uma aproximação explícita ao recorte empregado por Galor e Wainstock
(2025).

O perfil `monografia` corresponde ao universo ampliado apresentado
na Tabela B.3 e inclui adicionalmente a HTRPC.

As estimativas obtidas nos dois perfis não devem ser confundidas ou
combinadas como se correspondessem à mesma população de referência.

#### 3.2. Classificação racial

A agregação racial é construída a partir da variável `V2010`.

| Grupo analítico | Categorias oficiais do IBGE | Códigos |
|---|---|---|
| Brancos | Branca e Amarela | 1 e 3 |
| Negros | Preta e Parda | 2 e 4 |
| Indígenas | Indígena | 5 |

Formalmente:

```math
\mathcal{G}
=
\lbrace
\text{Brancos},
\text{Negros},
\text{Indígenas}
\rbrace
```

A função de classificação racial é dada por:

```math
g_i
=
\begin{cases}
\text{Brancos},
& V2010_i\in\lbrace1,3\rbrace,\\
\text{Negros},
& V2010_i\in\lbrace2,4\rbrace,\\
\text{Indígenas},
& V2010_i=5,\\
\mathrm{NA},
& \text{caso contrário}.
\end{cases}
```

A classificação original em cinco categorias (`raca5`) é preservada
para fins de auditoria.

Essa agregação constitui uma decisão analítica do estudo, não uma
classificação oficial adicional do IBGE.

Diferenças entre pretos e pardos, assim como diferenças entre brancos
e amarelos, são incorporadas ao componente interno dos respectivos
grupos agregados.

Nos domínios em que determinada categoria não possui observações
elegíveis, a decomposição é realizada sobre os grupos presentes,
registrando-se a ausência amostral da categoria.

A ausência de observações de determinado grupo não implica sua
inexistência na população.

#### 3.3. Domínios de análise

| Dimensão | Variável | Recorte |
|---|---|---|
| Território | `UF` | Brasil e 27 UFs |
| Sexo | `V2007` | Homens e mulheres |
| Idade | `V2009` | 25–34, 35–44, 45–54 e 55–64 anos |
| Escolaridade | `VD3004` | Superior completo versus demais níveis válidos |
| Grupamento ocupacional | `VD4011` | Três grupamentos analíticos |
| Posição na ocupação | `VD4007` | Empregados versus empregadores e trabalhadores por conta própria |
| Situação do domicílio | `V1022` | Urbana e rural |

Os grupamentos ocupacionais são definidos como:

| Grupamento analítico | Códigos VD4011 |
|---|---|
| Direção, profissões e técnicos | 1, 2 e 3 |
| Administração, serviços e operação | 4, 5 e 8 |
| Agropecuária, ofícios e ocupações elementares | 6, 7 e 9 |

Os códigos 10 e 11 não integram esses três recortes ocupacionais.

Esses agrupamentos não constituem uma escala de qualificação profissional.

Para a posição na ocupação:

| Grupo | Códigos VD4007 |
|---|---|
| Empregados | 1 |
| Empregadores e trabalhadores por conta própria | 2 e 3 |

Os trabalhadores familiares auxiliares, código 4, não integram esses
dois domínios.

Cada combinação de ano, conceito de renda, perfil e domínio possui
sua própria distribuição de rendimentos, partição racial e índice
total de desigualdade.

As decomposições por domínio não constituem parcelas aditivas do
índice nacional.

Os mapas utilizam a malha geográfica das 27 UFs de 2022, disponibilizada
pelo IBGE e acessada pelo pacote `geobr`, tanto para 2012 quanto para 2025.

---

### 4. Índices de Theil ponderados

#### 4.1. Fundamentos

Os índices de Theil pertencem à família dos índices de entropia
generalizada.

A entropia, no contexto distributivo, representa o afastamento de uma
distribuição em relação a uma situação de igualdade.

O Theil T corresponde ao índice de entropia generalizada com parâmetro
igual a 1, enquanto o Theil L corresponde ao parâmetro igual a 0:

```math
T=GE(1)
```

```math
L=GE(0)
```

O Theil L também é denominado desvio logarítmico médio
(*Mean Log Deviation* — MLD).

Os índices apresentam diferentes sensibilidades distributivas:

| Índice | Sensibilidade relativa |
|---|---|
| Theil T | Maior sensibilidade à cauda superior da distribuição |
| Theil L | Maior sensibilidade aos rendimentos relativamente baixos |

A propriedade central para esta investigação é a decomponibilidade
aditiva exata dos dois índices.

#### 4.2. Notação e totais ponderados

Considere uma amostra elegível com $`n`$ pessoas.

Sejam:

- $`i`$: índice que identifica a pessoa;
- $`g`$: índice que identifica o grupo racial;
- $`y_i`$: rendimento real estritamente positivo da pessoa $`i`$;
- $`w_i`$: peso amostral final da pessoa $`i`$ (`V1032`);
- $`W`$: total populacional ponderado;
- $`S`$: massa total de rendimentos ponderada;
- $`\mu`$: rendimento médio ponderado.

O total populacional estimado é:

```math
W
=
\sum_{i=1}^{n}w_i
```

A massa total de rendimentos estimada é:

```math
S
=
\sum_{i=1}^{n}w_i y_i
```

A renda média ponderada é:

```math
\mu
=
\frac{S}{W}
=
\frac{
\displaystyle\sum_{i=1}^{n}w_i y_i
}{
\displaystyle\sum_{i=1}^{n}w_i
}
```

Para cada grupo racial $`g`$, definem-se:

```math
W_g
=
\sum_{i\in g}w_i
```

```math
S_g
=
\sum_{i\in g}w_i y_i
```

```math
\mu_g
=
\frac{S_g}{W_g}
```

De maneira que:

```math
W=\sum_{g\in\mathcal{G}}W_g
```

```math
S=\sum_{g\in\mathcal{G}}S_g
```

A participação populacional do grupo $`g`$ é:

```math
p_g
=
\frac{W_g}{W}
```

A participação do grupo $`g`$ na massa total de rendimentos é:

```math
s_g
=
\frac{S_g}{S}
```

A relação entre participação populacional, participação na renda
e rendimento relativo é:

```math
s_g
=
p_g\frac{\mu_g}{\mu}
```

Por construção:

```math
\sum_{g\in\mathcal{G}}p_g=1
```

```math
\sum_{g\in\mathcal{G}}s_g=1
```

Além disso:

```math
\mu
=
\sum_{g\in\mathcal{G}}p_g\mu_g
```

#### 4.3. Índice de Theil T

O índice de Theil T ponderado é definido por:

```math
T
=
\frac{1}{W}
\sum_{i=1}^{n}
w_i
\frac{y_i}{\mu}
\ln\left(
\frac{y_i}{\mu}
\right)
```

Como $`S=W\mu`$, uma representação equivalente é:

```math
T
=
\sum_{i=1}^{n}
\frac{w_i y_i}{S}
\ln\left(
\frac{y_i}{\mu}
\right)
```

O índice atribui maior importância relativa às observações com maior
participação na massa de rendimentos.

No interior do grupo racial $`g`$:

```math
T_g
=
\sum_{i\in g}
\frac{w_i y_i}{S_g}
\ln\left(
\frac{y_i}{\mu_g}
\right)
```

em que $`T_g`$ representa a desigualdade interna do grupo racial $`g`$.

#### 4.4. Índice de Theil L

O índice de Theil L, ou desvio logarítmico médio, é definido por:

```math
L
=
\frac{1}{W}
\sum_{i=1}^{n}
w_i
\ln\left(
\frac{\mu}{y_i}
\right)
```

Equivalentemente:

```math
L
=
\sum_{i=1}^{n}
\frac{w_i}{W}
\ln\left(
\frac{\mu}{y_i}
\right)
```

No interior do grupo racial $`g`$:

```math
L_g
=
\sum_{i\in g}
\frac{w_i}{W_g}
\ln\left(
\frac{\mu_g}{y_i}
\right)
```

em que $`L_g`$ representa o desvio logarítmico médio interno do grupo.

Os dois índices são calculados sobre a mesma amostra elegível de cada
conceito, sem adição de constantes artificiais aos rendimentos.

Ambos são não negativos:

```math
T\geq0,
\qquad
L\geq0
```

Em uma distribuição perfeitamente igualitária:

```math
y_i=\mu,
\qquad
\forall i
```

tem-se:

```math
T=L=0
```

---

### 5. Decomposição aditiva da desigualdade racial

A propriedade de decomponibilidade aditiva permite separar o índice
total de desigualdade em dois componentes:

```math
I=I_D+I_E,
\qquad
I\in\lbraceT,L\rbrace
```

em que:

- $`I`$: índice total de desigualdade;
- $`I_D`$: componente dentro dos grupos (*within-group*);
- $`I_E`$: componente entre os grupos (*between-group*).

A decomposição constitui uma identidade matemática exata da distribuição
ponderada considerada, conforme a abordagem de Shorrocks (1980).

Não se trata de uma regressão ou de uma estratégia de identificação
causal.

#### 5.1. Decomposição do índice de Theil T

A decomposição é obtida mediante a identidade logarítmica:

```math
\ln\left(
\frac{y_i}{\mu}
\right)
=
\ln\left(
\frac{y_i}{\mu_g}
\right)
+
\ln\left(
\frac{\mu_g}{\mu}
\right)
```

Substituindo-a na expressão do índice total:

```math
T
=
\sum_{g\in\mathcal{G}}
\sum_{i\in g}
\frac{w_i y_i}{S}
\left[
\ln\left(
\frac{y_i}{\mu_g}
\right)
+
\ln\left(
\frac{\mu_g}{\mu}
\right)
\right]
```

Obtém-se a decomposição:

```math
T
=
\underbrace{
\sum_{g\in\mathcal{G}}s_gT_g
}_{T_D}
+
\underbrace{
\sum_{g\in\mathcal{G}}
s_g
\ln\left(
\frac{\mu_g}{\mu}
\right)
}_{T_E}
```

Portanto, o componente dentro dos grupos é:

```math
T_D
=
\sum_{g\in\mathcal{G}}s_gT_g
```

O componente entre os grupos é:

```math
T_E
=
\sum_{g\in\mathcal{G}}
s_g
\ln\left(
\frac{\mu_g}{\mu}
\right)
```

Assim:

```math
T=T_D+T_E
```

Como:

```math
\frac{\mu_g}{\mu}
=
\frac{s_g}{p_g}
```

o componente entre os grupos também pode ser escrito como:

```math
T_E
=
\sum_{g\in\mathcal{G}}
s_g
\ln\left(
\frac{s_g}{p_g}
\right)
```

Essa expressão corresponde à divergência de Kullback–Leibler entre
as participações dos grupos na renda e suas participações populacionais:

```math
T_E
=
D_{\mathrm{KL}}(s\Vert p)
```

#### 5.2. Decomposição do índice de Theil L

Para o Theil L, utiliza-se a identidade:

```math
\ln\left(
\frac{\mu}{y_i}
\right)
=
\ln\left(
\frac{\mu}{\mu_g}
\right)
+
\ln\left(
\frac{\mu_g}{y_i}
\right)
```

Substituindo essa expressão no índice total:

```math
L
=
\sum_{g\in\mathcal{G}}
\sum_{i\in g}
\frac{w_i}{W}
\left[
\ln\left(
\frac{\mu_g}{y_i}
\right)
+
\ln\left(
\frac{\mu}{\mu_g}
\right)
\right]
```

Obtém-se:

```math
L
=
\underbrace{
\sum_{g\in\mathcal{G}}p_gL_g
}_{L_D}
+
\underbrace{
\sum_{g\in\mathcal{G}}
p_g
\ln\left(
\frac{\mu}{\mu_g}
\right)
}_{L_E}
```

O componente dentro dos grupos é:

```math
L_D
=
\sum_{g\in\mathcal{G}}p_gL_g
```

O componente entre os grupos é:

```math
L_E
=
\sum_{g\in\mathcal{G}}
p_g
\ln\left(
\frac{\mu}{\mu_g}
\right)
```

Assim:

```math
L=L_D+L_E
```

Equivalentemente:

```math
L_E
=
\sum_{g\in\mathcal{G}}
p_g
\ln\left(
\frac{p_g}{s_g}
\right)
```

O componente externo do Theil L corresponde à divergência de
Kullback–Leibler na direção inversa:

```math
L_E
=
D_{\mathrm{KL}}(p\Vert s)
```

#### 5.3. Interpretação econômica dos componentes

O componente **dentro dos grupos** representa a desigualdade decorrente
da dispersão dos rendimentos individuais no interior de cada grupo
racial.

O componente **entre os grupos** representa a desigualdade que
permaneceria caso cada pessoa recebesse exatamente a renda média
de seu respectivo grupo racial.

Formalmente, considere a transformação hipotética:

```math
y_i^{*}=\mu_{g_i}
```

Nesse caso:

```math
T(y^{*})=T_E
```

```math
L(y^{*})=L_E
```

Se todos os grupos raciais apresentassem a mesma renda média:

```math
\mu_g=\mu,
\qquad
\forall g\in\mathcal{G}
```

então:

```math
T_E=L_E=0
```

Ainda assim, poderia existir desigualdade no interior dos grupos.

A principal diferença entre as decomposições dos dois índices é a
ponderação utilizada no componente interno:

| Índice | Ponderador do componente interno |
|---|---|
| Theil T | Participação do grupo na renda total ($`s_g`$) |
| Theil L | Participação populacional do grupo ($`p_g`$) |

#### 5.4. Participações percentuais

Para um índice genérico:

```math
I\in\lbraceT,L\rbrace
```

a participação percentual do componente dentro dos grupos é:

```math
P_D
=
100\frac{I_D}{I}
```

A participação percentual do componente entre os grupos é:

```math
P_E
=
100\frac{I_E}{I}
```

Pela identidade aditiva:

```math
P_E=100-P_D
```

Consequentemente:

```math
P_D+P_E=100
```

As participações específicas do Theil T são:

```math
P_D^{T}
=
100\frac{T_D}{T}
```

```math
P_E^{T}
=
100\frac{T_E}{T}
```

Para o Theil L:

```math
P_D^{L}
=
100\frac{L_D}{L}
```

```math
P_E^{L}
=
100\frac{L_E}{L}
```

As participações são matematicamente definidas quando o índice total
é estritamente positivo.

Computacionalmente, utiliza-se o limiar:

```math
I>10^{-12}
```

Esse limiar tem finalidade exclusivamente numérica, evitando a
divisão por valores indistinguíveis de zero dentro da precisão
computacional.

#### 5.5. Contribuições individuais dos grupos raciais

Além da decomposição agregada, calculam-se as contribuições absolutas
de cada grupo racial para o componente interno.

Para o Theil T:

```math
C_{T,g}
=
s_gT_g
```

Para o Theil L:

```math
C_{L,g}
=
p_gL_g
```

Por construção:

```math
\sum_{g\in\mathcal{G}}C_{T,g}
=
T_D
```

```math
\sum_{g\in\mathcal{G}}C_{L,g}
=
L_D
```

Essas contribuições constituem a base das figuras produzidas pelo
script `parcelas_intragrupo.R`.

Uma participação intragrupo elevada não implica ausência de disparidades
raciais.

Ela pode resultar de elevada dispersão interna, menor distância relativa
entre as rendas médias ou da combinação desses mecanismos.

Por esse motivo, são analisados conjuntamente:

- O nível total da desigualdade.
- Os componentes absolutos dentro e entre os grupos.
- As participações percentuais dos componentes.
- As contribuições internas de cada grupo.
- As rendas médias dos grupos raciais.
- As participações populacionais e na renda.

Nenhum desses componentes representa uma medida causal dos efeitos
da discriminação econômica.

---

### 6. Representação dos índices por totais ponderados

Para viabilizar a inferência estatística por linearização de Taylor,
os índices de Theil são reescritos como funções diferenciáveis de
totais ponderados.

Além dos totais populacionais e de renda, definem-se dois momentos
logarítmicos para cada grupo racial:

```math
Q_g
=
\sum_{i\in g}
w_i y_i\ln(y_i)
```

```math
H_g
=
\sum_{i\in g}
w_i\ln(y_i)
```

Os totais correspondentes para o conjunto da população são:

```math
Q
=
\sum_{g\in\mathcal{G}}Q_g
```

```math
H
=
\sum_{g\in\mathcal{G}}H_g
```

Portanto, os quatro totais fundamentais de cada grupo são:

| Símbolo | Definição | Interpretação |
|---|---|---|
| $`W_g`$ | $`\sum_{i\in g}w_i`$ | População ponderada do grupo |
| $`S_g`$ | $`\sum_{i\in g}w_iy_i`$ | Massa de rendimentos do grupo |
| $`Q_g`$ | $`\sum_{i\in g}w_iy_i\ln(y_i)`$ | Momento ponderado de renda vezes seu logaritmo |
| $`H_g`$ | $`\sum_{i\in g}w_i\ln(y_i)`$ | Soma ponderada dos logaritmos da renda |

#### 6.1. Representação do Theil T

Expandindo o logaritmo:

```math
T
=
\frac{1}{S}
\sum_i
w_i y_i
\left[
\ln(y_i)-\ln(\mu)
\right]
```

Portanto:

```math
T
=
\frac{Q}{S}
-
\ln(\mu)
```

Como:

```math
\mu=\frac{S}{W}
```

obtém-se:

```math
\boxed{
T
=
\frac{Q}{S}
-
\ln\left(
\frac{S}{W}
\right)
}
```

No interior de cada grupo:

```math
T_g
=
\frac{Q_g}{S_g}
-
\ln(\mu_g)
```

#### 6.2. Representação do Theil L

De maneira análoga:

```math
L
=
\frac{1}{W}
\sum_i
w_i
\left[
\ln(\mu)-\ln(y_i)
\right]
```

Logo:

```math
\boxed{
L
=
\ln\left(
\frac{S}{W}
\right)
-
\frac{H}{W}
}
```

Para cada grupo:

```math
L_g
=
\ln(\mu_g)
-
\frac{H_g}{W_g}
```

#### 6.3. Representação dos componentes internos

O componente interno do Theil T pode ser escrito como:

```math
T_D
=
\sum_g
\frac{S_g}{S}
\left[
\frac{Q_g}{S_g}
-
\ln(\mu_g)
\right]
```

Consequentemente:

```math
\boxed{
T_D
=
\frac{
Q-\displaystyle\sum_g S_g\ln(\mu_g)
}{S}
}
```

Para o Theil L:

```math
L_D
=
\sum_g
\frac{W_g}{W}
\left[
\ln(\mu_g)
-
\frac{H_g}{W_g}
\right]
```

Portanto:

```math
\boxed{
L_D
=
\frac{
\displaystyle\sum_g W_g\ln(\mu_g)-H
}{W}
}
```

#### 6.4. Representação dos componentes externos

Como:

```math
T_E=T-T_D
```

obtém-se:

```math
\boxed{
T_E
=
\frac{
\displaystyle\sum_g S_g\ln(\mu_g)
}{S}
-
\ln\left(
\frac{S}{W}
\right)
}
```

Analogamente:

```math
L_E=L-L_D
```

```math
\boxed{
L_E
=
\ln\left(
\frac{S}{W}
\right)
-
\frac{
\displaystyle\sum_g W_g\ln(\mu_g)
}{W}
}
```

Essas representações demonstram que os componentes externos dependem
apenas dos totais populacionais e de rendimentos dos grupos, enquanto
os componentes internos incorporam também os momentos logarítmicos.

Os somatórios por grupo consideram somente os grupos presentes na
amostra elegível e com denominadores positivos.

---

### 7. Inferência por linearização de Taylor

A decomposição dos índices de Theil é matematicamente exata para
a distribuição considerada. Entretanto, os índices estimados a partir
da PNAD Contínua estão sujeitos à variabilidade amostral.

A linearização de Taylor permite aproximar estatísticas não lineares
por combinações lineares de totais amostrais.

Essa aproximação possibilita estimar:

- Variâncias dos índices totais.
- Variâncias dos componentes internos.
- Variâncias dos componentes externos.
- Covariâncias entre os índices e seus componentes.
- Erros-padrão.
- Intervalos de confiança.
- Variâncias das participações percentuais.

A abordagem segue os fundamentos apresentados por Woodruff (1971),
Binder (1983), Deville (1999), Biewen e Jenkins (2006) e Lumley (2004).

A inferência não pressupõe independência entre pessoas pertencentes
ao mesmo conglomerado amostral.

#### 7.1. Vetor de totais

Para cada grupo racial, define-se o vetor:

```math
\theta_g
=
\begin{pmatrix}
W_g\\
S_g\\
Q_g\\
H_g
\end{pmatrix}
```

O vetor completo de totais é obtido pelo empilhamento dos blocos
correspondentes aos grupos raciais:

```math
\theta
=
\begin{pmatrix}
\theta_1\\
\theta_2\\
\vdots\\
\theta_G
\end{pmatrix}
```

em que $`G`$ representa o número de grupos presentes na decomposição.

Para cada pessoa $`i`$ e grupo $`g`$, define-se o vetor individual de
contribuições não ponderadas:

```math
x_{ig}
=
\begin{cases}
\begin{pmatrix}
1\\
y_i\\
y_i\ln(y_i)\\
\ln(y_i)
\end{pmatrix},
& \text{se }i\text{ é elegível e pertence a }g,\\
\begin{pmatrix}
0\\
0\\
0\\
0
\end{pmatrix},
& \text{caso contrário}.
\end{cases}
```

O vetor individual completo é:

```math
x_i
=
\begin{pmatrix}
x_{i1}\\
x_{i2}\\
\vdots\\
x_{iG}
\end{pmatrix}
```

Seja $`U`$ a população finita e $`s`$ a amostra selecionada.

O vetor populacional de totais é:

```math
\theta
=
\sum_{i\in U}x_i
```

Seu estimador por expansão é:

```math
\widehat{\theta}
=
\sum_{i\in s}w_i x_i
```

Esse estimador possui a forma de um total ponderado de
Horvitz–Thompson, ressalvando-se que os pesos finais da PNAD Contínua
incorporam calibração e ajustes por não resposta.

Portanto, não se pressupõe que os pesos finais correspondam
exclusivamente aos inversos das probabilidades de inclusão.

#### 7.2. Expansão multivariada de Taylor

Seja:

```math
F:
\mathbb{R}^{4G}
\longrightarrow
\mathbb{R}^{r}
```

uma função que transforma o vetor de totais em um conjunto de
estatísticas de interesse.

Por exemplo, para o Theil T:

```math
F_T(\theta)
=
\begin{pmatrix}
T\\
T_D\\
T_E\\
P_D^{T}\\
P_E^{T}
\end{pmatrix}
```

Para o Theil L:

```math
F_L(\theta)
=
\begin{pmatrix}
L\\
L_D\\
L_E\\
P_D^{L}\\
P_E^{L}
\end{pmatrix}
```

A expansão multivariada de primeira ordem em torno do vetor
populacional $`\theta`$ é:

```math
F(\widehat{\theta})
=
F(\theta)
+
J_F(\theta)
(\widehat{\theta}-\theta)
+
R_F
```

em que:

- $`J_F(\theta)`$ é a matriz jacobiana da função;
- $`R_F`$ representa os termos de ordem superior da expansão.

A matriz jacobiana é definida por:

```math
J_F(\theta)
=
\frac{
\partial F(\theta)
}{
\partial\theta^{\mathsf T}
}
```

Desprezando-se os termos de ordem superior:

```math
F(\widehat{\theta})-F(\theta)
\simeq
J_F(\theta)
(\widehat{\theta}-\theta)
```

Portanto, a matriz de variâncias e covariâncias das estatísticas
estimadas é aproximada por:

```math
\boxed{
\widehat{\mathrm{Var}}_d
\left[
F(\widehat{\theta})
\right]
\simeq
\widehat{J}
\widehat{V}_d(\widehat{\theta})
\widehat{J}^{\mathsf T}
}
```

em que:

```math
\widehat{J}
=
\left.
\frac{\partial F(\theta)}
{\partial\theta^{\mathsf T}}
\right\rvert_{\theta=\widehat{\theta}}
```

e $`\widehat{V}_d(\widehat{\theta})`$ representa a matriz estimada de
variâncias e covariâncias dos totais ponderados, considerando o
desenho amostral.

Essa expressão constitui a base da Equação 3.8 da monografia.

#### 7.3. Jacobianos analíticos

Para cada grupo $`g`$, utiliza-se a seguinte ordem dos totais:

```math
(W_g,S_g,Q_g,H_g)
```

O vetor de derivadas parciais de uma estatística escalar $`f`$ em
relação ao bloco correspondente ao grupo $`g`$ é:

```math
J_{f,g}
=
\left(
\frac{\partial f}{\partial W_g},
\frac{\partial f}{\partial S_g},
\frac{\partial f}{\partial Q_g},
\frac{\partial f}{\partial H_g}
\right)
```

As derivadas utilizadas no motor analítico são obtidas de forma
analítica, sem necessidade de aproximação por diferenças finitas.

##### 7.3.1. Jacobiano do Theil T

Partindo de:

```math
T
=
\frac{Q}{S}
-
\ln\left(
\frac{S}{W}
\right)
```

o diferencial total é:

```math
dT
=
\frac{1}{W}dW
-
\left(
\frac{Q}{S^2}
+
\frac{1}{S}
\right)dS
+
\frac{1}{S}dQ
```

Portanto:

```math
\boxed{
J_{T,g}
=
\left(
\frac{1}{W},
-\frac{Q}{S^2}-\frac{1}{S},
\frac{1}{S},
0
\right)
}
```

##### 7.3.2. Jacobiano do Theil L

Partindo de:

```math
L
=
\ln\left(
\frac{S}{W}
\right)
-
\frac{H}{W}
```

obtém-se:

```math
dL
=
\left(
-\frac{1}{W}
+
\frac{H}{W^2}
\right)dW
+
\frac{1}{S}dS
-
\frac{1}{W}dH
```

Assim:

```math
\boxed{
J_{L,g}
=
\left(
-\frac{1}{W}+\frac{H}{W^2},
\frac{1}{S},
0,
-\frac{1}{W}
\right)
}
```

##### 7.3.3. Jacobiano do componente interno do Theil T

Define-se o numerador:

```math
A_T
=
Q-\sum_gS_g\ln(\mu_g)
```

De modo que:

```math
T_D
=
\frac{A_T}{S}
```

Como:

```math
\mu_g=\frac{S_g}{W_g}
```

tem-se:

```math
d\left[S_g\ln(\mu_g)\right]
=
\left[\ln(\mu_g)+1\right]dS_g
-
\mu_gdW_g
```

Logo:

```math
dA_T
=
\sum_g
\left[
dQ_g
-
\left(\ln(\mu_g)+1\right)dS_g
+
\mu_gdW_g
\right]
```

Aplicando a regra do quociente:

```math
dT_D
=
\frac{dA_T}{S}
-
\frac{A_T}{S^2}dS
```

O jacobiano do componente interno é:

```math
\boxed{
J_{T_D,g}
=
\left(
\frac{\mu_g}{S},
-\frac{\ln(\mu_g)+1+T_D}{S},
\frac{1}{S},
0
\right)
}
```

O termo que contém $`T_D`$ decorre da variação do denominador e não
deve ser omitido na linearização.

##### 7.3.4. Jacobiano do componente interno do Theil L

Define-se:

```math
A_L
=
\sum_gW_g\ln(\mu_g)-H
```

De modo que:

```math
L_D
=
\frac{A_L}{W}
```

O diferencial do termo específico de cada grupo é:

```math
d\left[W_g\ln(\mu_g)\right]
=
\left[\ln(\mu_g)-1\right]dW_g
+
\frac{W_g}{S_g}dS_g
```

Portanto:

```math
dA_L
=
\sum_g
\left[
\left(\ln(\mu_g)-1\right)dW_g
+
\frac{W_g}{S_g}dS_g
-
dH_g
\right]
```

Aplicando novamente a regra do quociente:

```math
dL_D
=
\frac{dA_L}{W}
-
\frac{A_L}{W^2}dW
```

Obtém-se:

```math
\boxed{
J_{L_D,g}
=
\left(
\frac{\ln(\mu_g)-1-L_D}{W},
\frac{W_g}{WS_g},
0,
-\frac{1}{W}
\right)
}
```

##### 7.3.5. Jacobianos dos componentes externos

Como:

```math
I_E=I-I_D
```

o jacobiano do componente externo é dado por:

```math
\boxed{
J_{I_E,g}
=
J_{I,g}
-
J_{I_D,g}
}
```

Para o Theil T:

```math
J_{T_E,g}
=
J_{T,g}
-
J_{T_D,g}
```

Equivalentemente:

```math
\boxed{
J_{T_E,g}
=
\left(
\frac{1-\mu_g/\mu}{W},
\frac{\ln(\mu_g/\mu)-T_E}{S},
0,
0
\right)
}
```

Para o Theil L:

```math
J_{L_E,g}
=
J_{L,g}
-
J_{L_D,g}
```

Equivalentemente:

```math
\boxed{
J_{L_E,g}
=
\left(
\frac{\ln(\mu/\mu_g)-L_E}{W},
\frac{1-\mu/\mu_g}{S},
0,
0
\right)
}
```

Essas expressões confirmam que os componentes externos não dependem
diretamente dos momentos logarítmicos individuais $`Q_g`$ e $`H_g`$.

##### 7.3.6. Jacobianos das participações percentuais

A participação do componente interno é:

```math
P_D
=
100\frac{I_D}{I}
```

Aplicando a regra do quociente:

```math
dP_D
=
100
\left(
\frac{dI_D}{I}
-
\frac{I_D}{I^2}dI
\right)
```

Portanto:

```math
\boxed{
J_{P_D,g}
=
100
\left(
\frac{J_{I_D,g}}{I}
-
\frac{I_D}{I^2}J_{I,g}
\right)
}
```

Como:

```math
P_E=100-P_D
```

segue que:

```math
\boxed{
J_{P_E,g}
=
-J_{P_D,g}
}
```

Todos os jacobianos são avaliados nos totais efetivamente estimados
a partir da amostra.

#### 7.4. Variáveis linearizadas

Para uma estatística escalar $`f`$, define-se a variável linearizada
individual:

```math
\ell_{f,i}
=
\widehat{J}_f x_i
```

Essa variável corresponde à contribuição individual não ponderada
para a aproximação linear da estatística.

Sua contribuição ponderada é:

```math
w_i\ell_{f,i}
=
w_i\widehat{J}_f x_i
```

O peso amostral deve ser aplicado uma única vez.

Nas análises por domínio, define-se:

```math
x_{ig}
=
\mathbf{0}
```

para as pessoas que não pertencem ao domínio elegível.

Isso representa contribuição nula para os totais daquele domínio,
e não imputação de rendimento zero.

O quadro amostral anual completo é preservado para a estimação
das variâncias.

#### 7.5. Variância por UPA e estrato

Sejam:

- $`h`$: índice do estrato amostral;
- $`j`$: índice da UPA dentro do estrato;
- $`m_h`$: número de UPAs amostradas no estrato $`h`$.

O vetor de totais ponderados da UPA $`j`$, pertencente ao estrato
$`h`$, é definido por:

```math
X_{hj}
=
\sum_{i\in(h,j)}w_i x_i
```

A média dos vetores de totais das UPAs no interior do estrato é:

```math
\overline{X}_h
=
\frac{1}{m_h}
\sum_{j=1}^{m_h}X_{hj}
```

Sob a aproximação de primeiro estágio com reposição, sem correção
para população finita, a contribuição de um estrato com pelo menos
duas UPAs para a matriz de variâncias e covariâncias é:

```math
\boxed{
\widehat{V}_h
=
\frac{m_h}{m_h-1}
\sum_{j=1}^{m_h}
\left(
X_{hj}-\overline{X}_h
\right)
\left(
X_{hj}-\overline{X}_h
\right)^{\mathsf T}
}
```

Essa expressão é aplicável quando:

```math
m_h\geq2
```

A matriz de variâncias e covariâncias dos totais é obtida pela soma
das contribuições dos estratos, incluindo o tratamento específico
para os estratos com uma única UPA:

```math
\widehat{V}_d(\widehat{\theta})
=
\sum_{h:m_h\geq2}\widehat{V}_h
+
\sum_{h:m_h=1}\widehat{V}_h^{\mathrm{ajuste}}
```

A variância aproximada de uma estatística escalar $`\widehat{f}`$ é:

```math
\boxed{
\widehat{\mathrm{Var}}_d(\widehat{f})
\simeq
\widehat{J}_f
\widehat{V}_d(\widehat{\theta})
\widehat{J}_f^{\mathsf T}
}
```

A covariância aproximada entre duas estatísticas $`\widehat{f}`$
e $`\widehat{q}`$ é:

```math
\boxed{
\widehat{\mathrm{Cov}}_d
(\widehat{f},\widehat{q})
\simeq
\widehat{J}_f
\widehat{V}_d(\widehat{\theta})
\widehat{J}_q^{\mathsf T}
}
```

#### 7.6. Implementação do desenho amostral em R

O desenho amostral é especificado mediante o pacote `survey`:

```r
options(
  survey.lonely.psu = "adjust",
  survey.adjust.domain.lonely = FALSE
)

desenho <- survey::svydesign(
  ids     = ~UPA,
  strata  = ~Estrato,
  weights = ~V1032,
  data    = dados,
  nest    = TRUE
)
```

Não se utiliza correção para população finita (FPC).

Os totais e sua matriz conjunta de variâncias e covariâncias são
estimados por meio de:

```r
survey::svytotal()
```

A transformação da matriz de covariâncias dos totais na matriz
de covariâncias dos índices é realizada mediante os jacobianos
analíticos.

A implementação geral pode ser representada por:

```r
V_indices <- J %*% V_totais %*% t(J)

EP_indices <- sqrt(diag(V_indices))
```

O quadro anual completo é mantido nas análises por domínio.

Os registros não elegíveis possuem contribuições nulas para os
totais do domínio, preservando-se a estrutura de estratos e UPAs.

#### 7.7. Tratamento de estratos com uma única UPA

A ocorrência de estratos contendo uma única UPA impede a aplicação
direta da fórmula de variância baseada na dispersão entre conglomerados
do mesmo estrato.

A especificação principal utiliza:

```r
options(
  survey.lonely.psu = "adjust",
  survey.adjust.domain.lonely = FALSE
)
```

A opção `"adjust"` adota uma convenção de centragem global para
o tratamento dos estratos unitários.

A análise de sensibilidade utiliza alternativamente:

```r
options(
  survey.lonely.psu = "average",
  survey.adjust.domain.lonely = FALSE
)
```

A opção `"average"` utiliza a contribuição média dos estratos não
unitários como referência para o tratamento da variância.

Essas alternativas modificam a estimação da variância, mas não os
valores pontuais dos índices e componentes.

A existência de uma única UPA informativa em determinado domínio
não equivale necessariamente à existência de um estrato originalmente
unitário no desenho amostral completo.

A análise de sensibilidade para 2025 é executada pelo script:

`run_sensibilidade_lonely.R`

#### 7.8. Variância dos componentes externos

Como:

```math
I_E=I-I_D
```

a variância do componente externo é:

```math
\boxed{
\widehat{\mathrm{Var}}_d(I_E)
=
\widehat{\mathrm{Var}}_d(I)
+
\widehat{\mathrm{Var}}_d(I_D)
-
2\widehat{\mathrm{Cov}}_d(I,I_D)
}
```

Na implementação, essas variâncias e covariâncias são estimadas
mediante a aproximação por linearização de Taylor.

O termo de covariância é indispensável, uma vez que o índice total
e seu componente interno são estimados a partir da mesma amostra.

#### 7.9. Variância da participação intragrupo

A participação intragrupo é uma função não linear do índice total
e de seu componente interno:

```math
P_D
=
100\frac{I_D}{I}
```

Considere a função:

```math
f(I_D,I)
=
100\frac{I_D}{I}
```

Suas derivadas parciais são:

```math
\frac{\partial P_D}{\partial I_D}
=
\frac{100}{I}
```

```math
\frac{\partial P_D}{\partial I}
=
-\frac{100I_D}{I^2}
```

Aplicando a linearização de Taylor, obtém-se:

```math
\boxed{
\begin{aligned}
\widehat{\mathrm{Var}}_d(P_D)
\simeq
100^2
\Bigg[
&
\frac{
\widehat{\mathrm{Var}}_d(I_D)
}{I^2}
\\
&+
\frac{
I_D^2
\widehat{\mathrm{Var}}_d(I)
}{I^4}
\\
&-
\frac{
2I_D
\widehat{\mathrm{Cov}}_d(I_D,I)
}{I^3}
\Bigg]
\end{aligned}
}
```

Os valores de $`I`$ e $`I_D`$ nessa expressão são avaliados nas
estimativas pontuais.

Essa expressão considera conjuntamente:

1. A incerteza amostral do componente interno.
2. A incerteza amostral do índice total.
3. A covariância entre o componente interno e o índice total.

Desconsiderar a covariância equivaleria a tratar duas estatísticas
obtidas da mesma distribuição como independentes, hipótese que
não é adotada neste estudo.

Como:

```math
P_E=100-P_D
```

tem-se:

```math
\widehat{\mathrm{Var}}_d(P_E)
=
\widehat{\mathrm{Var}}_d(P_D)
```

Além disso:

```math
\widehat{\mathrm{Cov}}_d(P_E,P_D)
=
-\widehat{\mathrm{Var}}_d(P_D)
```

Portanto, os erros-padrão das duas participações são iguais:

```math
\widehat{\mathrm{EP}}_d(P_E)
=
\widehat{\mathrm{EP}}_d(P_D)
```

#### 7.10. Erros-padrão

Para uma estatística escalar estimada $`\widehat{f}`$, o erro-padrão
é definido como a raiz quadrada da variância estimada:

```math
\boxed{
\widehat{\mathrm{EP}}_d(\widehat{f})
=
\sqrt{
\widehat{\mathrm{Var}}_d(\widehat{f})
}
}
```

O erro-padrão mede a variabilidade amostral do estimador sob o
desenho amostral adotado.

Erros-padrão menores indicam maior precisão amostral, enquanto
erros-padrão maiores indicam maior incerteza da estimativa.

Para as participações percentuais, os erros-padrão são expressos
em pontos percentuais.

#### 7.11. Intervalos de confiança

Os intervalos de confiança são construídos mediante uma aproximação
normal pontual.

Para um nível de confiança de:

```math
1-\alpha=0{,}95
```

utiliza-se:

```math
z_{1-\alpha/2}
=
1{,}959964
```

O intervalo de confiança de 95% para uma estatística $`\widehat{f}`$
é definido por:

```math
\boxed{
IC_{95\%}(\widehat{f})
=
\left[
\widehat{f}
-
1{,}959964
\widehat{\mathrm{EP}}_d(\widehat{f}),
\;
\widehat{f}
+
1{,}959964
\widehat{\mathrm{EP}}_d(\widehat{f})
\right]
}
```

Para a participação intragrupo:

```math
IC_{95\%}(P_D)
=
\left[
P_D
-
1{,}959964
\widehat{\mathrm{EP}}_d(P_D),
\;
P_D
+
1{,}959964
\widehat{\mathrm{EP}}_d(P_D)
\right]
```

Os intervalos não são artificialmente truncados em 0% ou 100%.

Eventuais limites fora desse intervalo representam uma consequência
da aproximação normal, e não participações populacionais admissíveis.

A inferência é pontual, aproximada e condicionada à especificação
do desenho amostral disponível nos microdados públicos.

#### 7.12. Comparações entre anos e domínios

A comparação formal entre duas estimativas exigiria considerar a
variância da diferença:

```math
\Delta f
=
\widehat{f}_b-\widehat{f}_a
```

A variância dessa diferença seria:

```math
\begin{aligned}
\mathrm{Var}_d(\Delta f)
=
&
\mathrm{Var}_d(\widehat{f}_b)
+
\mathrm{Var}_d(\widehat{f}_a)
\\
&-
2\mathrm{Cov}_d
(\widehat{f}_b,\widehat{f}_a)
\end{aligned}
```

O estudo não modela a covariância decorrente da rotação amostral
entre anos.

Consequentemente, as comparações temporais são descritivas e não
constituem testes formais de diferenças entre estimativas.

---

### 8. Auditoria, consistência numérica e precisão

#### 8.1. Identidades matemáticas

O motor analítico utiliza identidades matemáticas para verificar
a consistência dos resultados.

Identidades da decomposição:

```math
T=T_D+T_E
```

```math
L=L_D+L_E
```

Identidades das participações:

```math
P_D^{T}+P_E^{T}=100
```

```math
P_D^{L}+P_E^{L}=100
```

Identidades dos totais:

```math
W=\sum_gW_g
```

```math
S=\sum_gS_g
```

```math
Q=\sum_gQ_g
```

```math
H=\sum_gH_g
```

Identidades distributivas:

```math
\sum_gp_g=1
```

```math
\sum_gs_g=1
```

```math
\mu=\sum_gp_g\mu_g
```

Identidades das contribuições intragrupo:

```math
T_D=\sum_gs_gT_g
```

```math
L_D=\sum_gp_gL_g
```

Identidades dos jacobianos:

```math
J_T=J_{T_D}+J_{T_E}
```

```math
J_L=J_{L_D}+J_{L_E}
```

```math
J_{P_D}+J_{P_E}=0
```

Essas propriedades permitem identificar inconsistências matemáticas
ou computacionais durante o processamento das bases.

#### 8.2. Estimativas com baixa precisão

A política de divulgação distingue dois conceitos:

- **Calculabilidade:** existência de uma estimativa pontual
  matematicamente válida.
- **Precisão estatística:** capacidade de realizar inferência confiável
  sobre o parâmetro populacional.

Estimativas pontuais matematicamente válidas não são automaticamente
suprimidas em razão de:

- Pequeno número de observações.
- Pequeno tamanho amostral efetivo.
- Elevado coeficiente de variação.
- Pequeno número de UPAs informativas.
- Ausência amostral de determinada categoria racial.

Esses casos são sinalizados nos diagnósticos de qualidade e
precisão estatística.

Erros-padrão não identificáveis permanecem como `NA`.

Nenhuma estimativa de variância ou erro-padrão é artificialmente
fabricada.

Em particular, um índice de Theil calculado sobre uma amostra com
uma única observação pode ser matematicamente igual a zero.

Esse resultado representa exclusivamente a ausência de dispersão
na amostra observada, não uma demonstração de igualdade na população.

#### 8.3. Auditorias de tratamento

O repositório inclui procedimentos de auditoria referentes a:

- Integridade dos arquivos originais.
- Identificação das visitas anuais.
- Integridade das chaves domiciliares.
- Rendimentos originalmente iguais a zero.
- Rendimentos originalmente ausentes.
- Rendimentos negativos e não finitos.
- Perdas de elegibilidade por conceito de renda.
- Perdas decorrentes da construção domiciliar.
- Cobertura dos grupos raciais.
- Estratos e UPAs disponíveis.
- Erros-padrão ausentes.
- Intervalos de confiança.
- Sensibilidade ao tratamento de UPAs solitárias.
- Correspondência entre resultados computacionais e resultados
  apresentados na monografia.

A documentação complementar está disponível em `docs/`, incluindo
as decisões metodológicas, fórmulas de Taylor, auditorias das figuras,
correções aplicadas e notas de reprodução.

A implementação analítica concentra-se principalmente nos arquivos:

```text
R/02_prepare.R
R/03_theil_taylor.R
R/04_process.R
R/06_diagnostics.R
```

---

## Como reproduzir

### Requisitos

- R >= 4.1.
- Aproximadamente 2,5 GB para armazenamento dos arquivos ZIP oficiais.
- Aproximadamente 35 GB livres para os arquivos TXT e Parquet.
- Dependências especificadas em `instalar_pacotes.R`.

### Etapa 0 — Instalação das dependências

```bash
Rscript instalar_pacotes.R
```

Nenhum pacote é instalado automaticamente durante a execução
do motor analítico.

### Etapa 1 — Download dos microdados

```bash
Rscript baixar_microdados.R
```

Alternativamente, os arquivos podem ser baixados manualmente
do FTP oficial do IBGE e armazenados em:

```text
dados/zip_files/
```

Consulte `dados/README.md` para informações adicionais.

### Etapa 2 — Construção das bases anuais

```bash
Rscript construir_bases.R
```

Para construir apenas a base de determinado ano:

```bash
Rscript construir_bases.R 2025
```

O processamento segue o fluxo:

```text
ZIP oficial do IBGE
        |
        v
Extração dos arquivos TXT
        |
        v
Leitura dos microdados
        |
        v
Validação e auditoria
        |
        v
Construção dos arquivos Parquet nominais
        |
        v
Verificação dos hashes de referência
```

Ao final, os hashes são comparados com:

```text
dados/manifest_parquets_referencia.csv
```

Essa verificação permite identificar a correspondência dos arquivos
construídos com as bases utilizadas na monografia.

### Etapa 3 — Execução do motor analítico

Recomenda-se inicialmente uma execução piloto para 2025:

```bash
Rscript run.R 2025
```

Para executar todos os anos, de 2012 a 2025:

```bash
Rscript run.R
```

Essa etapa realiza:

- Tratamento dos rendimentos.
- Deflacionamento.
- Construção dos conceitos domiciliares.
- Aplicação dos critérios de elegibilidade.
- Construção dos domínios de análise.
- Estimação dos índices de Theil T e Theil L.
- Decomposição aditiva.
- Linearização de Taylor.
- Estimação dos erros-padrão.
- Construção dos intervalos de confiança.
- Geração de tabelas, figuras e mapas.
- Produção das auditorias e diagnósticos.

### Etapa 4 — Contribuições intragrupo

```bash
Rscript parcelas_intragrupo.R
```

Esse script gera as figuras das contribuições de cada grupo racial
para o componente interno dos índices de Theil.

### Etapa 5 — Reprodução das figuras

Para reproduzir as figuras a partir dos resultados armazenados,
sem necessidade de reprocessar os arquivos Parquet:

```bash
Rscript replot.R
```

### Etapa 6 — Análise de sensibilidade

Para comparar o tratamento de estratos com uma única UPA:

```bash
Rscript run_sensibilidade_lonely.R average 2025
```

---

### Testes automatizados

O script `run.R` executa os testes sintéticos antes do processamento
quando:

```r
run_tests_first = TRUE
```

O teste principal está localizado em:

```text
tests/run_synthetic_tests.R
```

As suítes adicionais incluem:

```text
tests/test_parcelas_intragrupo.R
tests/test_outputs_integridade.R
tests/test_prepare_eligibilidade.R
tests/test_diagnostics.R
tests/test_comparacao_sensibilidade.R
tests/test_filtros_data_table.py
```

Os testes verificam propriedades matemáticas, integridade das saídas,
critérios de elegibilidade, diagnósticos e consistência dos resultados.

### Configuração

As configurações de execução encontram-se exclusivamente em:

```text
config/config.R
```

Alternativamente, podem ser utilizadas as variáveis de ambiente:

```text
PNAD_RAIZ
PNAD_DATA_SUBDIR
PNAD_DEFLATOR
```

Os scripts não utilizam `setwd()` e localizam automaticamente
a própria pasta.

Os arquivos Parquet originais não são sobrescritos.

### Correspondência entre código e monografia

| Etapa | Seção da monografia | Implementação |
|---|---|---|
| Construção das bases anuais | 3.1 e 3.2 | `construir_bases.R` e `R/construir_bases/` |
| Identificação das visitas, domicílios e moradores | 3.1.1 | `R/01_load_data.R` |
| Deflacionamento | 3.2, Equação 3.1 | `R/02_prepare.R` |
| Construção da ETRPC e HTRPC | 3.2, Equação 3.2 | `R/02_prepare.R` |
| População de referência e domínios | 3.2.1 | `R/02_prepare.R` |
| Índices de Theil T e L | 3.3 | `R/03_theil_taylor.R` |
| Decomposição aditiva | 3.3, Equações 3.3–3.7 | `R/03_theil_taylor.R` e `R/04_process.R` |
| Linearização de Taylor | 3.4, Equação 3.8 | `R/03_theil_taylor.R` |
| Derivação dos jacobianos | Apêndice A.4 | `R/03_theil_taylor.R` |
| Variâncias e covariâncias | Apêndices A.5–A.7 | `R/03_theil_taylor.R` |
| Tabelas 4.1, 4.2 e B.1–B.3 | Capítulo 4 e Apêndice B | `tabelas/decomposicoes_*.csv` |
| Figuras 4.1–4.15 | Capítulo 4 | `R/05_plots.R` |
| Contribuições intragrupo | Capítulo 4 | `parcelas_intragrupo.R` |
| Diagnósticos e auditorias | 3.4 e Apêndice A.7 | `R/06_diagnostics.R` e `diagnostico_*.R` |

---

## Resultados incluídos

O diretório `resultados/` contém os produtos congelados utilizados
na versão final da monografia.

Seu conteúdo inclui:

- Figuras f01–f10 em PDF, PNG e SVG.
- Mapas f07.
- 44 arquivos CSV de tabelas.
- 84 arquivos CSV de auditoria.
- Resultados da análise de sensibilidade `adjust × average`.
- Auditorias de perdas amostrais.
- Auditorias da construção das bases anuais.
- Resultados da revisão final.
- Registros das execuções originais.

Consulte:

```text
resultados/README.md
```

para a correspondência detalhada entre os arquivos do repositório,
as figuras e as tabelas apresentadas na monografia.

As saídas produzidas por novas execuções são armazenadas em:

```text
outputs/
```

Esse diretório não é versionado, permitindo preservar separadamente
os resultados originais da monografia e os resultados de novas
execuções.

---

## Limitações

A interpretação dos resultados deve considerar as limitações
metodológicas discutidas na monografia.

### Universo de renda positiva

A utilização exclusiva de rendimentos estritamente positivos
constitui uma decisão específica do estudo.

Os resultados não representam a desigualdade de toda a população
brasileira, incluindo pessoas com rendimento nulo.

### Seleção decorrente da construção da ETRPC

A exigência de rendimento observado e positivo para todos os
moradores elegíveis com 14 anos ou mais produz um universo
domiciliar particularmente restritivo.

As exclusões decorrentes dessa construção são documentadas nas
auditorias, incluindo aproximadamente 155 mil domicílios excluídos
em 2025.

### Subdeclaração e concentração no topo

Os microdados da PNAD Contínua estão sujeitos a limitações de
declaração e cobertura dos rendimentos mais elevados.

Não são realizadas correções da cauda superior da distribuição
ou integrações com registros tributários.

Embora a sub-representação de rendimentos elevados possa afetar
os índices totais, não é possível determinar antecipadamente
a direção de seu efeito sobre a participação intragrupo.

### Comparações temporais

A rotação amostral entre anos não é modelada explicitamente.

A decomposição não é dinâmica e as comparações entre anos
possuem caráter descritivo.

### Comparabilidade internacional

A classificação racial brasileira não corresponde diretamente
às categorias de ancestralidade utilizadas por Galor e Wainstock
(2025).

A agregação territorial por Unidades da Federação também não
constitui um equivalente direto das Public Use Microdata Areas
(PUMAs) dos Estados Unidos.

### Inferência estatística

A linearização de Taylor utiliza uma aproximação baseada no
desenho amostral disponível nos microdados públicos da PNAD
Contínua.

Os erros-padrão não reproduzem necessariamente os procedimentos
internos de estimação de variância empregados pelo IBGE.

### Ausência de interpretação causal

A decomposição dos índices de Theil constitui uma identidade
matemática da distribuição observada.

Os componentes dentro e entre os grupos não devem ser
interpretados como estimativas causais dos efeitos da
discriminação econômica.

---

## Citação

Caso utilize os códigos, resultados ou procedimentos metodológicos
deste repositório, cite a monografia:

**SILVA, Luiz Mario Andrade Gomes da.** Anatomia da Desigualdade
Brasileira. Monografia (Bacharelado em Ciências Econômicas) —
Universidade de Brasília, Brasília, 2026. Orientador:
Carlos Alberto Ramos.

### Referência em BibTeX

```bibtex
@monograph{silva2026anatomia,
  author      = {Silva, Luiz Mario Andrade Gomes da},
  title       = {Anatomia da Desigualdade Brasileira},
  year        = {2026},
  address     = {Brasília},
  institution = {Universidade de Brasília},
  type        = {Monografia de Bacharelado em Ciências Econômicas},
  note        = {Orientador: Carlos Alberto Ramos}
}
```

### Referência teórica principal

GALOR, Oded; WAINSTOCK, Daniel C. **Anatomy of US Inequality**.
NBER Working Paper No. 34558, 2025.

Disponível em:

https://www.nber.org/papers/w34558

### Fonte dos dados

INSTITUTO BRASILEIRO DE GEOGRAFIA E ESTATÍSTICA (IBGE).
**Pesquisa Nacional por Amostra de Domicílios Contínua
(PNAD Contínua)**.

Microdados anuais por visita, dicionários, arquivos de leitura,
deflatores e malhas geográficas.

Disponível em:

https://www.ibge.gov.br/

---

## Licença

O código e o material de elaboração própria deste repositório
são disponibilizados sob a licença [MIT](LICENSE).

Os dados oficiais do IBGE incluídos em `dados/docs/` pertencem
ao Instituto Brasileiro de Geografia e Estatística.

Consulte `dados/README.md` para informações sobre as fontes
e a organização dos arquivos oficiais.

As estimativas, tabelas, figuras, mapas e demais resultados
decorrem de elaboração própria a partir dos microdados da
PNAD Contínua.
