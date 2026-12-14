# Correção do teste em `run_sensibilidade_lonely.R`

## Problema relatado

Ao executar `Rscript run_sensibilidade_lonely.R adjust 2025` (ou `average 2025`),
o script parava **antes de ler a PNAD 2025** na verificação de
`tests/run_synthetic_tests.R`:

```r
all(mini$summary$metodo_EP == "Taylor: gradiente analitico de totais HT; survey/UPA/Estrato")
```

O código de `R/03_theil_taylor.R` passou a registrar também a opção de UPA única
no campo `metodo_EP` (por exemplo, `; lonely_psu=adjust`). O teste ainda
comparava com o texto anterior, incompatível com o resultado correto.

## Correção realizada

- A verificação foi separada em prefixo da metodologia (Taylor) e sufixo da opção de UPA única.
- O teste constrói `mini_cfg$lonely_psu` a partir da opção escolhida na execução.
- `options(survey.lonely.psu=...)` é restaurada ao sair do teste, mesmo que ele falhe.
- A função de inferência, suas derivadas e os caminhos de saída permaneceram intocados.
- Os anos impressos durante a preparação sintética de deflatores (como `Ano 2012`)
  fazem parte dos **testes**, não representam reprocessamento do ano 2012.

## Como rodar no terminal, na raiz de `PNAD_Taylor_Repo`

```powershell
Rscript run_sensibilidade_lonely.R adjust 2025
Rscript run_sensibilidade_lonely.R average 2025
```

Os cenários usam saídas separadas em
`outputs/sensibilidade_lonely/adjust/` e
`outputs/sensibilidade_lonely/average/`, sem alterar os CSVs principais.

Não adote automaticamente `adjust` ou `average` no resultado oficial: são
análises de sensibilidade que precisam ser sustentadas pela documentação do
desenho amostral da PNAD.

## Escopo de validação

Esta correção foi auditada de forma estática. Não houve reprocessamento dos
Parquets nem execução de R neste ambiente.
