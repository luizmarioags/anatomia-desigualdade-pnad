# Correção pontual — `elegivel_domicilio` e data.table

Erro reportado ao executar `source("diagnostico_desenho_2025.R")`:

```text
Error in [.data.table at R/02_prepare.R:95
'elegivel_domicilio' is not found in calling scope
```

## Causa

A expressão `d[!elegivel_domicilio, EDTPC := NA_real_]` usa `!elegivel_domicilio`
como único símbolo lógico no primeiro argumento de `data.table::[`. Algumas versões
de `data.table` interpretam o argumento como consulta a um objeto no ambiente
chamador, em vez de filtro da coluna.

## Correções realizadas

1. `d[elegivel_domicilio == FALSE, EDTPC := NA_real_]`
2. `d[elegivel_domicilio == FALSE, `:=`(ETRPC = NA_real_, HTRPC = NA_real_)]`

O segundo ponto foi corrigido preventivamente porque repetia o mesmo padrão e
seria alcançado logo depois no processamento.

## Execução e verificação

1. Substitua **somente** `R/02_prepare.R` por esta versão, sem substituir `config/config.R`
   caso já tenha configurado os caminhos locais.
2. Teste sem abrir os Parquets: `source("tests/test_prepare_eligibilidade.R")`.
3. Teste o ano 2025: `source("diagnostico_desenho_2025.R")`.
4. Em seguida retome a investigação dos intervalos de confiança.

Esta correção não altera as equações do Theil, os gradientes de Taylor nem as
regras de visita e raça. **Não recalcula nem preenche erros-padrão ausentes.**
A reexecução com os microdados e no R instalado pelo usuário é necessária para
validar a etapa final do diagnóstico.
