# Retificações explícitas do autor — 19/11/2026

Estas decisões **prevalecem sobre as menções conflitantes** no PDF da monografia e na primeira versão do repositório.

## Regra de visitas

| Período | Visita utilizada |
|---|---|
| 2012–2019 | A1 |
| 2020–2021 | A5 |
| 2022–2025 | A1 |

O uso de A5 em 2022 na metodologia era erro de digitação. A configuração não deve procurar automaticamente A5 em 2022.

## Classificação racial DEFINITIVA

| Rótulo da análise | V2010 (cor/raça declarada) |
|---|---|
| Brancos | 1 (branca) + 3 (amarela) |
| Negros | 2 (preta) + 4 (parda) |
| Indígenas | 5 (indígena) |

A regra aplica-se tanto ao perfil `monografia` quanto ao perfil `figuras` para Theil T, Theil L e suas decomposições. As cinco categorias da variável `raca5` ficam armazenadas apenas para auditabilidade. Ausências/valores não válidos continuam NA, sem imputação.

## Trecho sugerido para incluir na metodologia (LaTeX)

```latex
Na decomposição da desigualdade por raça/cor, adotam-se três grupos
analíticos mutuamente exclusivos, construídos a partir da variável
V2010 da PNAD Contínua: brancos, reunindo pessoas que se declararam
brancas ou amarelas; negros, reunindo pessoas que se declararam pretas
ou pardas; e indígenas, compreendendo pessoas que se declararam
indígenas. Registros sem informação válida de raça/cor não são
atribuídos a nenhum grupo. Essa agregação é aplicada uniformemente
às estimações nacional, por unidade da Federação e por subdomínio,
bem como aos índices de Theil T e L.

Para a série anual de 2012 a 2025, utiliza-se a primeira visita nos
anos de 2012 a 2019 e 2022 a 2025, e a quinta visita em 2020 e 2021.
A indicação anterior da quinta visita para 2022 foi um erro de digitação.
```

## Verificações incluídas

- `tests/run_synthetic_tests.R`: assegura A5 em 2020/21 e A1 em 2022/23, além do mapeamento exato de V2010 para as três categorias.
- `R/04_process.R`: usa a mesma variável `raca3` para ambos os perfis.
- `R/05_plots.R`: a faixa cinza destaca exclusivamente 2020 e 2021, e a legenda registra a volta à A1 em 2022.

**Importante:** alteração de visita ou agrupamento racial modifica o objeto estimado e pode modificar os resultados. Este pacote é uma correção de código; não há novas estimativas numéricas sem reprocessar os microdados no ambiente R.
