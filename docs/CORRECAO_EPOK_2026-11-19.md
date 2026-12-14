# Correcao de `data.table` em `make_ci_diagnostics()`

## Erro exibido

`source("replot.R")` falhava em `R/06_diagnostics.R`, na expressao:

```r
ausentes <- d[!ep_ok, .(ano, perfil, renda, dominio, ...)]
```

A mensagem `ep_ok is not found in calling scope` ocorre porque a expressao
`!ep_ok` no seletor `i` pode ser interpretada por determinados caminhos de
avaliacao de `data.table` como a busca de um objeto no escopo externo.

## Correcao

```r
ausentes <- d[ep_ok == FALSE, .(ano, perfil, renda, dominio, ...)]
```

A coluna `ep_ok` e calculada assim:

```r
d[, ep_ok := is.finite(EP) & EP >= 0 &
               is.finite(IC95_inf) & is.finite(IC95_sup)]
```

Como `is.finite()` retorna TRUE ou FALSE, a coluna `ep_ok` nunca e NA.
O teste `ep_ok == FALSE` seleciona exclusivamente estimativas sem EP/IC.
Foi usado `data.table::copy()` para nao modificar o objeto original de
resultados com a coluna auxiliar.

## Procedimento

1. Substitua `R/06_diagnostics.R` pela versao desta entrega.
2. No RStudio / Positron, na raiz `PNAD_Taylor_Repo`, execute:

```r
source("tests/test_diagnostics.R")
source("replot.R")
```

3. Confira `outputs/auditoria/diagnostico_ep_resumo.csv` e
   `outputs/auditoria/diagnostico_ep_ausente.csv`.

`replot.R` nao recalcula Theil nem Taylor; apenas le
`outputs/tabelas/decomposicoes_todos_anos.csv`, cria o diagnostico e redesenha
as figuras. Um IC ausente na origem permanecera ausente; nao se deve fabricar EP.

## Limites desta entrega

O ZIP passou por verificacao estrutural e de conteudo, mas nao foi testado em
R nesta sessao. O teste incluido permite validar a mudanca no R instalado
no seu computador.
