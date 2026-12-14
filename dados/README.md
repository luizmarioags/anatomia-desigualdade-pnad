# Dados

Esta pasta organiza os insumos e bases da monografia. Nenhum dado pessoal está presente;
tudo vem de divulgações oficiais do IBGE (dados abertos, citar a fonte).

## Estrutura

| Subpasta | Conteúdo | Versionado no Git? |
|---|---|---|
| `docs/` | `deflator_PNADC_2025.xls` (fatores CO2/CO2e a preços médios de 2025) e o PDF oficial de documentação do deflator | Sim |
| `docs/inputs/` | 14 "input cards" oficiais de leitura (um por ano/visita; autoridade de parsing) | Sim |
| `docs/dics/` | 12 dicionários oficiais `.xls` (significado, unidade e categorias das variáveis) | Sim |
| `zip_files/` | 14 ZIPs oficiais de microdados anuais (~2,5 GB no total) | **Não** (baixar do IBGE) |
| `txt/` | TXTs extraídos dos ZIPs (~20 GB) | **Não** (gerados por `construir_bases.R`) |
| `parquet_files/` | 14 Parquets anuais `PNADC_YYYY_AX.parquet` (~3,2 GB) | **Não** (gerados por `construir_bases.R`) |
| `manifest_parquets_referencia.csv` | Hashes md5/sha256, tamanho e visita dos 14 Parquets exatamente como usados na monografia | Sim |

## Download dos microdados (ZIPs)

Fonte oficial (FTPS/HTTPS do IBGE):

```
https://ftp.ibge.gov.br/Trabalho_e_Rendimento/Pesquisa_Nacional_por_Amostra_de_Domicilios_continua/Anual/Microdados/Visita/
```

Política de visitas fixada pela metodologia (sem exceções):

| Anos | Visita | Arquivo esperado em `zip_files/` |
|---|---|---|
| 2012–2019, 2022–2025 | **A1** (1ª visita) | `PNADC_<ano>_visita1_<rev>.zip` |
| 2020–2021 | **A5** (5ª visita) | `PNADC_<ano>_visita5_<rev>.zip` |

Nomes das revisões utilizadas na monografia (2022 = A1 é decisão do estudo; ver Seção 3.1 da monografia):

```
PNADC_2012_visita1_20250822.zip   PNADC_2019_visita1_20250822.zip
PNADC_2013_visita1_20250822.zip   PNADC_2020_visita5_20250822.zip
PNADC_2014_visita1_20250822.zip   PNADC_2021_visita5_20250822.zip
PNADC_2015_visita1_20251210.zip   PNADC_2022_visita1_20250822.zip
PNADC_2016_visita1_20250822.zip   PNADC_2023_visita1_20250822.zip
PNADC_2017_visita1_20250822.zip   PNADC_2024_visita1_20251119.zip
PNADC_2018_visita1_20250822.zip   PNADC_2025_visita1_20260923.zip
```

Download assistido:

```bash
Rscript baixar_microdados.R            # todos os 14 anos (~2,5 GB)
Rscript baixar_microdados.R 2025       # apenas 2025
```

Se o IBGE publicar revisões com nomes novos, baixe manualmente mantendo o padrão
`PNADC_<ano>_visita<1|5>_*.zip` em `zip_files/`; o inventário de fontes casa por
padrão e valida ano/visita pelo conteúdo.

O deflator e os PDFs/dicionários desta pasta já estão incluídos; em caso de
atualização oficial, as fontes ficam em `.../Visita/Documentacao_Geral/`
(deflator e documentação) e nas pastas anuais (input cards e dicionários).

## Reprodução das bases (Parquets)

Após baixar os ZIPs:

```bash
Rscript construir_bases.R              # constrói os 14 Parquets + auditorias
Rscript construir_bases.R 2025         # apenas o ano informado
```

O processo valida se os Parquets gerados reproduzem byte a byte os arquivos
usados na monografia, comparando hashes com `manifest_parquets_referencia.csv`.
Divergências normalmente indicam novas revisões oficiais dos microdados.
