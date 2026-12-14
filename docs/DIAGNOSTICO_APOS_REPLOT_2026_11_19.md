# Diagnóstico após replot.R – 19/11/2026

## Situação observada

- 17.000 de 47.600 estatísticas possuem EP/IC95% ausente.
- O componente nacional ETT/Brasil/2025 não possui intervalo de confiança.
- A saída ocupacional de 2025 não contém os três estratos de qualificação.

Esses problemas NÃO invalidam automaticamente as estimativas pontuais, mas impedem
tratar os gráficos como resultados inferenciais completos. Variâncias não devem ser
preenchidas com zero, com interpolação ou com valores de outro método.

## Ordem recomendada

1. Sem reprocessar: `source("diagnostico_rapido.R")`.
2. Examine `outputs/auditoria/investigacao_ep_por_aviso.csv`. Se aparece `svytotal: ...`
   a causa exata foi capturada no repositório; não assuma automaticamente que é uma UPA solitária.
3. Examine `outputs/auditoria/investigacao_ocupacao_codigos_2025.csv` e `investigacao_dominios_2025.csv`.
   Se a distribuição de `VD4011` não tem os valores esperados, conferir o dicionário
   oficial e a origem do Parquet ANTES de modificar a recodificação.
4. Para diagnóstico limitado a 2025: `source("diagnostico_desenho_2025.R")`.
   O script compara `survey.lonely.psu="fail"` com `"adjust"` APENAS como sensibilidade
   e escreve os resultados **separadamente**, sem alterar nenhuma estimação oficial.
5. Só depois de identificar a causa e aprovar o tratamento estatístico, alterar
   o código e executar novamente `run.R` para recomputar os erros-padrão.

## Sobre a linearização de Taylor

A aproximação matemática de Taylor aplica-se às estatísticas como função não linear
os totais de Horvitz–Thompson. Isso não determina por si só o tratamento de estratos
com uma única UPA. `survey.lonely.psu="adjust"` centra a UPA isolada no valor médio
nacional aproximado; é uma opção de estimação e não recuperação de informação
indisponível. Exige respaldo no desenho, além de registro na metodologia.

## Sobre as categorias de qualificação

O código converte `VD4011` para inteiro e mapeia 1:9 para três grupos. A ausência
desses grupos no CSV estimado pode decorrer de valores fora da lista, NA no Parquet,
seleção de domínio ou erro da estimação. O diagnóstico mostra a distribuição original;
não se deve presumir que seja apenas um problema de zeros à esquerda.

## Comparabilidade dos resultados

Mantenha: A1 em 2022; A5 em 2020-2021; Brancos = brancos+amarelos;
Negros = pretos+pardos; indígenas separados. O arquivo principal de
estimativas permanece intocado nesta versão de diagnóstico.
