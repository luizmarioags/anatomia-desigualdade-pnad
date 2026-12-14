# Diagnóstico dos gráficos e do aviso geom_errorbarh

## Alterações desta versão

1. `geom_errorbarh()` substituído por `geom_errorbar(orientation="y")`, sem mudança nos dados.
2. Os componentes `Q` e `H` voltaram a usar `log(y)` para todas as rendas estritamente positivas, inclusive 0 < y < 1. Nenhuma constante é adicionada.
3. `VD4011` é normalizada numericamente. O IBGE registra categorias ocupacionais em 2 dígitos, por exemplo `"01"`, `"06"`; a comparação anterior com `1:9` poderia perder todos os domínios ocupacionais. As categorias 10/11 continuam NA na tipologia simplificada e são auditadas.
4. Os rótulos duplicados no painel direito foram ocultados; eles permanecem no painel esquerdo.
5. As figuras agora explicitam quando os IC95% estão ausentes, em vez de apresentar somente pontos silenciosamente.
6. Nova rotina `make_ci_diagnostics()`: gera `outputs/auditoria/diagnostico_ep_resumo.csv` e `diagnostico_ep_ausente.csv`.
7. O `run_year()` exporta frequências de `VD4011`, `VD4011_cod` e `ocupacao` para `outputs/auditoria/ocupacoes_codigos_ANO.csv`.
8. `replot.R` gera novamente os gráficos usando os CSVs existentes, sem reexecutar 2012--2025.

## Investigação dos intervalos de confiança ausentes

O script original define `config$lonely_psu = "fail"`; quando uma UPA solitária provoca erro de variância em `survey::svytotal()`, `taylor_decomposition()` mantém corretamente o ponto, mas define EP/IC95% como NA. As camadas `geom_errorbar*` descartam essas observações com `na.rm=TRUE`.

**Não foi demonstrado sem os CSVs que UPAs solitárias são a causa efetiva do problema observado.** O CSV `diagnostico_ep_ausente.csv` mostra o campo `avisos` e permite confirmar a hipótese. A nova versão NÃO altera automaticamente `lonely_psu`: substituir por `"adjust"` é uma decisão de método que precisa ser justificada no texto e documentada para a PNAD. O pacote survey admite as opções `fail`, `adjust`, `average` etc. `adjust` ainda é linearização de Taylor, não bootstrap, mas representa tratamento aproximado de estratos com UPA única.

## Diferenças dos rendimentos domiciliares

Os gráficos originais mostravam ETRPC=92,95% e EDTPC=91,78% de parcela intragrupo (Theil T, 2025). Os gráficos novos mostram ETRPC=94,54% e EDTPC=94,30%. Como a inferência de Taylor não altera pontos, verificar `R/02_prepare.R`, principalmente:

- Exclusão de domicílios inteiros da ETRPC se algum adulto tiver rendimento ausente;
- Definição do numerador ETRPC e do denominador de moradores elegíveis;
- Se `VD5002` corresponde exatamente ao conceito EDTPC da versão anterior;
- Diferenças nos universos por renda e no filtro de 25 a 64 anos na força de trabalho;
- Deflatores e perda amostral, usando `cobertura_ANO.csv`.

**Não atribuir as diferenças das estimativas à linearização de Taylor** e não considerar o novo capítulo validado apenas porque as identidades `Total = Dentro + Entre` fecham.

## Execução

1. Para corrigir apenas os gráficos e obter diagnóstico imediato: `Rscript replot.R` (no terminal, na raiz do repositório).
2. Para recalcular com correções de `VD4011` e logaritmos: `Rscript run.R` (demora e requer Parquets). Salve os CSVs atuais antes de reprocessar.
3. Conferir `diagnostico_ep_resumo.csv` e `diagnostico_ep_ausente.csv`. Verificar se o aviso inclui `svytotal: ...` ou `vcov contem NA/Inf`.
4. Só se os registros sustentarem a necessidade e após justificar o tratamento, considerar `lonely_psu = "adjust"` em `config/config.R` e reexecutar **todo o cálculo das variâncias**. Nunca inferir novos intervalos somente com `replot.R`.

**Validação:** alterações inspecionadas estaticamente; este ambiente não tem R, pacotes R ou acesso aos Parquets da rede, portanto o reprocessamento e a renderização de `ggplot2` devem ser testados na máquina do pesquisador.
