# Diagnostico 2025 e politica de estratos com uma UPA

## Evidencias

- 819 estratos no arquivo lido; 6 possuem uma UPA no conjunto total de 2025.
- 146.974 elegiveis com ETT positiva, 25–64 anos e forca de trabalho.
- 145.776 elegiveis com categoria ocupacional definida (99,18%).
- A proporcao intragrupo nacional para Theil T/ETT/2025 = 93,37716%.
- `lonely_psu=fail`: sem erro padrao porque o estrato 1620020 possui uma UPA.
- `lonely_psu=adjust`: EP de 0,3277027 ponto percentual, IC95% normal
  aproximadamente [92,73486%; 94,01946%].
- A auditoria historica aponta 3.400 estimativas sem EP por ano em 2012, 2021,
  2023, 2024 e 2025: 17.000 no total; todas essas linhas citam UPA unica.

## O que o metodo 'adjust' faz

Centraliza a contribuicao dos estratos com uma UPA na media geral do desenho
em vez da media impossivel de estimar dentro desse estrato. Essa aproximacao
estabiliza a variancia e costuma ser conservadora, mas NAO e uma observacao
adicional nem representa informacao inexistente. 'average' atribui aos
estratos unitarios a media da contribuicao dos demais estratos.

## Procedimento recomendado antes de adotar um metodo definitivo

1. Confirmar com dicionarios/arquivos do IBGE a estrutura e a formacao dos
   estratos e UPAs, incluindo se ha estratos de certeza/autorrepresentativos.
2. Conferir a variacao da quantidade de UPAs por estrato em cada ano e a
   consistencia dos identificadores entre trimestre/ano.
3. Executar comparacao de 'adjust' com 'average' no universo principal e nas UFs
   pequenas. Preservar `fail` como controle de identificacao estrita.
4. Se optar por 'adjust', justificar explicitamente na metodologia e registrar
   os parametros, com resultados de sensibilidade em apendice.
5. Dominios com pouca informacao devem manter pontuais com alerta; NA nao deve
   ser convertido arbitrariamente em zero. Nao usar 'certainty' sem evidencia
   de PSU de certeza. Nao presumir que 'adjust' e oficialmente recomendado pelo
   IBGE sem verificar documentacao especifica.

## Como executar sem sobreescrever o processo original

Terminal R:

```text
Rscript run_sensibilidade_lonely.R adjust 2025
Rscript run_sensibilidade_lonely.R average 2025
```

Tudo fica em `outputs/sensibilidade_lonely/<metodo>/`.
Apenas apos a escolha metodologica final, editar `config/config.R` e rodar
`Rscript run.R` com todos os anos para construir o consolidado oficial.
**Atencao**: `Rscript run.R 2025` sobrescreve o CSV consolidado com APENAS 2025.

## Sobre a qualificacao ocupacional

O diagnostico atual identifica 145.776 trabalhadores classificados; se as
categorias ainda nao aparecerem nas figuras, isso pode se dever a resultados
CSV antigos. `replot.R` NAO reprocessa os microdados, so plota os CSVs.
Reprocessar e conferir `outputs/auditoria/ocupacoes_codigos_2025.csv` e
`outputs/tabelas/decomposicoes_2025.csv` antes de gerar `f04`.

Referencia: documentacao do pacote survey, help(surveyoptions) e help(svyrecvar).
