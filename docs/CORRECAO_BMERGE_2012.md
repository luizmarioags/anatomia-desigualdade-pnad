# Correção do erro `bmerge(): x.Ano (integer) and i.Ano (character)`

## Problema observado

Ao executar `source("run.R")`, o processo concluiu os testes sintéticos e parou
na leitura do ano de 2012, durante a união de microdados aos deflatores.

A mensagem decorre de tipos incompatíveis em uma chave `data.table`.
No código desta versão, `load_deflators()` já convertia `Ano`, `Trimestre` e
`UF` em inteiros. Já `read_year()` não normalizava os tipos lidos do Parquet;
uma coluna `Ano` armazenada como texto passa pelas primeiras comparações,
mas causa o erro no `merge()`.

## Correção

- `R/00_utility.R`: `integer_key_strict()` aceita identificadores inteiros
  expressos por números, caracteres ou fatores, após validação estrita.
- `R/01_load_data.R`: normaliza `Ano`, `Trimestre` e `UF` tanto no deflator
  como nos microdados, ANTES das verificações de ano e unidade da Federação.
- `R/02_prepare.R`: `join_deflators_strict()` normaliza novamente ambos
  os lados e rejeita fatores duplicados, fatores ausentes e chaves inválidas.
- `tests/run_synthetic_tests.R`: acrescenta um teste de regressão com `Ano`
  textual do Parquet, `Ano` inteiro no deflator, `Trimestre` como factor e
  `UF` com código textual. Testa também falhas por duplicação e ausência.

Não há imputação de deflatores faltantes, nem alteração dos conceitos de renda,
da agregação racial, do uso de A1 em 2022 ou da inferência por Taylor.

## Execução pelo RStudio ou Positron

Abra o projeto `PNAD_Taylor_Repo` como diretório de trabalho e execute:

```r
source("run.R")
```

Para processar inicialmente apenas 2012, em um terminal:

```sh
Rscript run.R 2012
```

Para examinar as classes antes da execução, no R:

```r
# Depois de carregar os módulos do projeto
str(read_year(config, 2012)[, .(Ano, Trimestre, UF)])
str(load_deflators(config)[, .(Ano, Trimestre, UF)])
```

## Validação

Os novos testes foram redigidos para R + data.table, mas ainda precisam ser
**executados no ambiente local**: não há R instalado nem microdados na
máquina de geração deste pacote. A correção é verificada estaticamente;
ela ainda não comprova a execução anual de 2012 a 2025.

## Método de inferência

Esta correção se restringe à chave de junção de deflatores e não modifica
`R/03_theil_taylor.R`: a variância permanece obtida pela linearização de
Taylor com o plano amostral complexo. Sem os Parquets reais, não é possível
atestar as estimativas da PNAD após a alteração.
