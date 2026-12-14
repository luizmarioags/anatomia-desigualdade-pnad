# INSTRUÇÕES DE REPRODUÇÃO — PNAD_Taylor_Repo

## 1. Ambiente

- R ≥ 4.2 (testado em **R 4.6.1 ucrt**, Windows; em R antigo, literais UTF-8 dos scripts podem exigir `--encoding=UTF8`).
- Pacotes: `data.table`, `survey`, `arrow`, `readxl`, `ggplot2`, `ggthemes`, `patchwork`, `sf`, `geobr` (mapas; opcional se usar malha local), `pdftools` (só para inspeção de PDFs).
- Dados em rede UNC: rode os comandos a partir da raiz `...\\TCC_PNAD_2026\PNAD_Taylor_Repo` (PowerShell ou Rgui). Evite `cmd.exe` com diretório de trabalho UNC.

## 2. Reproduzir as figuras a partir dos CSVs já estimados (sem tocar em microdados)

```r
Rscript replot.R
```

Lê `outputs/tabelas/decomposicoes_todos_anos.csv`, recria diagnósticos de EP/IC e as 12 famílias de figuras + 3 mapas em `outputs/figuras/` e `outputs/mapas/` (PDF vetorial, PNG 300 dpi e SVG). Duração ≈ 30 s.

**Mapas (geobr):** a malha de 2022 é baixada na primeira execução. Em rede corporativa o caminho `%TEMP%` curto pode causar "Windows error 3". Soluções:
```powershell
# Opção A (uma vez): TMP em caminho longo antes de rodar
$env:TMP = "C:\Users\<USUARIO>\AppData\Local\Temp"; $env:TEMP = $env:TMP
Rscript replot.R
# Opção B (recomendado): malha local em cache
#   config$map_local <- "C:\caminho\malha_uf_2022.rds"   # RDS de sf; ver outputs/revisao_final/scripts/regen_revisao_final.R
```

## 3. Processamento completo da PNAD (estimativas de 2012–2025)

```r
Rscript run.R
```

Executa: testes sintéticos → leitura dos parquets (`Data/Anual/Parquet Files/PNADC_YYYY_AX.parquet`, A5 apenas em 2020/2021) → deflatores CO2/CO2e → preparação (elegibilidade V2005, rendas, raça) → decomposições Theil T/L com Taylor por perfil → tabelas + auditoria + figuras. Duração ≈ 12 min/ano.

**Atenção:** `Rscript run.R <ano>` reescreve `decomposicoes_todos_anos.csv` contendo apenas os anos daquela sessão. Para restaurar a série completa, rode `Rscript run.R` sem argumentos.

## 4. Testes

```r
Rscript tests\run_synthetic_tests.R        # matemática: identidades, gradientes, visitas, as_int_code, raça
Rscript tests\test_prepare_eligibilidade.R # elegibilidade V2005 e cobertura VD4011 sobre o parquet de 2025
Rscript tests\test_diagnostics.R           # relatório de EP/IC
Rscript tests\test_outputs_integridade.R   # integridade dos outputs (independente de microdados)
```

Os quatro são aprovados no estado atual (21/11/2026). O `run.R` executa a suíte sintética automaticamente antes de processar.

## 5. Auditoria da revisão final (reproduzir os entregáveis)

Scripts preservados em `outputs/revisao_final/scripts/` (copie-os para a raiz ou ajuste os caminhos):

| Script | Gera |
|---|---|
| `auditoria_revisao_final.R` (parte A) | `auditoria_inferencia.csv`, `rendimentos_domiciliares.csv`, `cobertura_rendimentos.csv`, `cobertura_racial_mapas.csv`, `validacao_graficos.csv`, `inspecao_pdf_texto.csv` |
| `auditoria_parte_b.R` | `estratos_upas_por_ano.csv`, `estratos_desenho_dominio_2025.csv`, `cobertura_posicao_vd4007_2025.csv` |
| `png_audit.ps1` | `inspecao_png_margens.csv`, painel de prévia e pares antes/depois (PowerShell + GDI+) |
| `regen_revisao_final.R` | regeneração das figuras com malha local (modelo para `map_local`) |
| `patch_rotulo_posicao.R` | patch histórico do rótulo "Autônomos" (já aplicado; mantido para rastreabilidade) |

Execução: `Rscript <script>` a partir da raiz (PowerShell: `powershell -NoProfile -ExecutionPolicy Bypass -File png_audit.ps1`).

## 6. Estrutura de saídas

```
outputs/
  tabelas/    decomposicoes_YYYY.csv, grupos_YYYY.csv, decomposicoes_todos_anos.csv
  auditoria/  cobertura_YYYY.csv, zeros_YYYY.csv, deflator_YYYY.csv, parquet_YYYY.csv (md5),
              diagnostico_ep_*.csv, auditoria_ETRPC_EDTPC_2025.csv, comparacao_rendas_domiciliares_2025.csv
  figuras/    PDF | PNG | SVG  (f01..f09; f04b principal + alias f04b_qualificacao)
  mapas/      f07_mapa_2012, f07_mapa_2025, f07_mapas_2012_2025
  sensibilidade_lonely/  adjust/ average/ comparacao_adjust_average.csv
  revisao_final/  auditoria/ (todos os CSVs da revisão) + figuras/ + mapas/ + comparacoes/ + previa/ + scripts/
```

Relatórios: `docs/AUDITORIA_FINAL_14_FIGURAS.md`, `docs/ALTERACOES_METODOLOGICAS.md`, `docs/AUDITORIA_ETRPC_EDTPC_FINAL.md`, `docs/AUDITORIA_RENDIMENTOS_DOMICILIARES.md`, `docs/RELATORIO_REVISAO_FINAL.md`, `docs/DECISOES_METODOLOGICAS.md`.

## 7. Regras de ouro (preservadas)

- Nunca alterar `survey.lonely.psu="adjust"` para "ganhar" intervalos; nunca imputar EP; nunca suprimir pontuais válidos.
- Zeros de renda → `NA` (auditados); índices só sobre rendas positivas; nunca `log(pmax(y,1))`.
- Mudanças que afetem pontuais devem ser anunciadas em documento **antes** e validadas isoladamente **antes** de substituir resultados oficiais.
- A pasta original de scripts `...\\pnad_modular_package\\R` é somente consulta — nunca modificar.
