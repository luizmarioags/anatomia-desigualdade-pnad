# Auditoria da Etapa 1 — Anatomia da Desigualdade Brasileira

> Nota do repositório definitivo: este pacote já está extraído em `R/auditoria_amostral/auditoria_etapa1/`.
> A descoberta automática procura os Parquets em `dados/parquet_files/` (ou na árvore original
> `Data/Anual/Parquet Files` quando `PNAD_PROJETO` apontar para ela) e o deflator em `dados/docs/`.
> As referências abaixo a "ZIP" referem-se à entrega original; o conteúdo é idêntico.

## Como executar

1. Extraia **todo** o ZIP, mantendo a subpasta R junto dos arquivos principais.
2. No R/RStudio, instale os pacotes necessários, caso ainda não estejam instalados:

```r
install.packages(c("data.table", "arrow", "survey", "ggplot2", "readxl", "PNADcIBGE"))
```

3. Abra `00_config.R`. Se quiser executar inicialmente apenas 2025, mude `years <- 2025L`; depois restaure `2012:2025`. Defina `data_dir` (pasta dos Parquets) e `deflator_file` (mesmo arquivo da monografia). Se vazios, o programa tenta localizar a pasta e, em sessão interativa, pede a seleção de arquivos. A configuração de `lonely_psu` deve coincidir com a execução original (`adjust` por padrão). O ZIP não inclui o run.R/config original, logo não foi possível confirmar os caminhos de dados nem esse parâmetro diretamente. Não selecione arquivos de deflação de outra versão.
4. No console do RStudio:

```r
source(file.choose(), encoding = "UTF-8")
```

Selecione **run_auditoria.R**, não o ZIP. Alternativamente, execute `Rscript run_auditoria.R` com caminhos definidos no config.

As funções originais 00–04 estão copiadas sem alteração. Nenhuma base original, script original ou figura da monografia é sobrescrita. Não se exige o script 05 ou 06 para estes outputs. O módulo lê um ano por vez, mas as análises de todos os domínios e os downloads podem exigir bastante memória, tempo e espaço em disco.

## Local das saídas

`TCC_PNAD_2026/outputs/auditoria_etapa1/AAAAMMDD_HHMMSS_PID/`, ou `outputs/auditoria_etapa1/` junto do script caso a raiz não exista. A configuração `output_dir` permite escolher outro diretório. Cada execução possui pasta exclusiva. `status_execucao.csv` registra anos concluídos ou com erro; `tabelas/erros.csv` registra falhas de domínios. Se houver anos faltantes, as tabelas consolidadas são parciais. Gráficos em PDF e PNG 300 dpi, um gráfico por arquivo. Não há arquivos de resultados numéricos simulados no ZIP.

## Tabelas e interpretação

| CSV consolidado (em tabelas/) | Uso |
|---|---|
| `perdas.csv` | Fluxo cumulativo e perdas exclusivas por ano, perfil, conceito, domínio e grupo. Inclui n bruto e população ponderada; retenção após a etapa 05 usa a população antes dos filtros de raça e renda. Etapa 02 delimita o domínio; por exemplo, uma categoria de faixa etária já delimita a idade. Não somar linhas dos domínios. |
| `motivos.csv` | Estados de renda, condicionais à elegibilidade e raça válida. Distingue zero observado, zero recodificado sinalizado, negativo, NA sem histórico de zero, NA sem flag de zero e causas domiciliares. |
| `rendas_originais.csv` | Diagnóstico bruto por cinco categorias (inclusive classificação inválida), variável e estado; flags conhecidas e conflitos. |
| `domicilios.csv` | Domicílios distintos não ponderados, incluídos/excluídos da ETRPC, e motivos sobrepostos (não somar). |
| `selecao_ETRPC.csv` | Pessoas elegíveis, incluídas/excluídas, renda média condicional à renda positiva, composição por grupo, sexo, área, escolaridade e UF. Número de domicílios distintos dentro de cada célula não é aditivo; não é estimativa de domicílios expandidos. |
| `amostra_comum.csv` | Cinco conceitos calculados na amostra própria e na interseção dos cinco universos e rendas positivas. Comparações descritivas, não causais. |
| `robustez.csv` | T e L, total/dentro/entre/participações, partições de 3 e 5 grupos, mesma amostra e pesos, diferença 5−3, cobertura, ICs individuais; diferença não possui IC conjunto. Taylor de cinco grupos nacional por padrão; `robust_taylor_all <- TRUE` para todos os domínios. |
| `precisao.csv` | Estimativas da especificação principal e Taylor original, EP, IC, CV, cobertura e avisos. Não truncar IC nem substituir EP ausente por zero. |
| `cobertura.csv` | n, população, UPAs, estratos, Kish e retenção por grupo, inclusive células com zero observações; partição principal e original. Kish não incorpora efeito de conglomerados. |
| `grupos.csv` | Momentos, médias e índices internos de grupos observados, calculados na rotina Taylor principal. |
| `pesos.csv`, `pesos_UF.csv` | Proveniência, comparação individual e agregada de pesos. |
| `visitas.csv` | Visitas do estudo versus as da divulgação de rendimentos do IBGE. |
| `apendice_*.csv`, `alertas_*.csv` | Recortes compactos para apêndice e diagnóstico. |

O fluxo não imputa zeros nem classifica todo NA como zero anterior. Se o Parquet já foi recodificado e perdeu as flags, a distinção não é recuperável exclusivamente a partir dele; consulte os microdados nominais originais. `NA_sem_flag_zero` significa flag FALSE, não prova de que a renda originalmente fosse NA antes de todo processamento. A condição domiciliar exige todos os moradores elegíveis de 14+ com renda positiva e idade conhecida, conforme o script original. Menores continuam no denominador. A seleção não é interpretada como efeito causal.

## Verificação de reponderação

O IBGE anunciou em 15/08/2025 a nova estrutura de ponderação baseada no Censo de 2022 (NT 02/2025). O módulo `08_pesos.R` tenta baixar microdados anuais da MESMA visita de cada ano usando PNADcIBGE (`labels=FALSE`, `deflator=FALSE`, `design=FALSE`, `reload=TRUE`) para uma pasta nova por ano. Compara V1032 por Ano, Trimestre, UF, UPA, V1008, V1014, V2003; verifica duplicidade, cobertura bilateral, peso e discrepância por UF. Registra hashes e arquivos baixados que estiverem disponíveis. A opção `verify_official <- FALSE` desativa os downloads sem afirmar que pesos estão verificados. Um download falho, chave incompatível, referência incompleta ou pacote ausente gera resultado inconclusivo. Divergência não implica automaticamente versão antiga: verificar alterações de registros, chaves e precisão de armazenamento. Coincidência demonstra concordância com a referência obtida na execução, não prova isoladamente a data em que o Parquet foi criado. Não substituir pesos nem alterar arquivos originais automaticamente.

Fontes oficiais:
- https://www.ibge.gov.br/estatisticas/sociais/populacao/17270-pnad-continua.html?edicao=46417
- https://www.ibge.gov.br/estatisticas/sociais/trabalho/2511-np-pnadcontinua/17270-pnad-continua.html?edicao=39587
- https://gabriel-assuncao.r-universe.dev/PNADcIBGE/doc/manual.html

## Regras para interpretar a robustez racial

A classificação de três grupos permanece como principal (Brancos = branca + amarela; Negros = preta + parda; Indígenas separados). Cinco categorias são exercício complementar. Mantendo a mesma amostra, o total T/L deve permanecer constante; o componente entre não pode diminuir ao refinar a partição, salvo tolerância numérica. Não se exige número mínimo de registros para divulgar pontuais calculáveis. Domínios com categoria ausente ou n pequeno devem ser sinalizados, não suprimidos automaticamente. A interpretação dos resultados é condicionada ao universo de renda positiva. Não inferir significância a partir de ICs individuais.

## Correção textual

O arquivo `correcao_pagina_30.txt` é gerado automaticamente. A visita do estudo muda em 2020 e 2022, e não em 2023. O IBGE usa A5 de 2020 a 2022 na divulgação oficial de rendimentos; o estudo deliberadamente usa A1 em 2022. Não mudar a série principal.

## Limitações desta entrega

Código desenvolvido a partir dos scripts enviados, não executado contra os Parquets da rede do Ipea, que não foram disponibilizados. Não há R instalado no ambiente de elaboração. As rotinas de download dependem da disponibilidade de microdados e da versão atual de PNADcIBGE. Não há resultados ou conclusões empíricas antecipadas. Revise os logs antes de incorporar outputs na monografia.
