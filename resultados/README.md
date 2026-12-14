# Resultados da monografia

Congelamento (**snapshot**) dos resultados efetivamente utilizados na
monografia *Anatomia da Desigualdade Brasileira* (Silva, 2026, UnB), tal como
produzidos pelo pipeline `PNAD_Taylor_Repo` em 21–23/11/2026 e pelas auditorias
de amostra de 22–24/11/2026. Uma nova execução completa (`Rscript run.R`,
`Rscript parcelas_intragrupo.R` etc.) grava em `outputs/` na raiz do
repositório — esta pasta **não** é sobrescrita pelo código.

## Correspondência com a monografia

| Item da monografia | Arquivo-fonte aqui |
|---|---|
| Figura 4.1 / 4.2 (contribuições intragrupo por grupo, T e L) | `figuras/PNG/f10_parcelas_intragrupo_figuras_T.png` / `..._L.png` |
| Figura 4.3 (decomposição por conceito, 2025) | `figuras/*/f01_conceitos.*` |
| Figura 4.4 (Theil T × Theil L, 2025) | `figuras/*/f09_theil_l.*` |
| Figura 4.5 (trajetórias ETT e EDTPC, 2012–2025) | `figuras/*/f02_trajetorias.*` |
| Figura 4.6 (parcela dentro nos 5 conceitos) | `figuras/*/f03_cinco_series.*` |
| Figura 4.7 (escolaridade) | `figuras/*/f04a_escolaridade.*` |
| Figura 4.8 (grupamentos ocupacionais) | `figuras/*/f04b_grupamentos_ocupacionais.*` (alias antigo `f04b_qualificacao`) |
| Figura 4.9 (posição no trabalho) | `figuras/*/f06a_posicao.*` |
| Figura 4.10 (sexo) | `figuras/*/f05a_sexo.*` |
| Figura 4.11 (faixas etárias) | `figuras/*/f05b_faixa_etaria.*` |
| Figura 4.12 (urbano/rural) | `figuras/*/f06b_area.*` |
| Figuras 4.13/4.14 (mapas por UF, 2012/2025) | `mapas/PNG/f07_mapa_2012.png`, `mapas/PNG/f07_mapa_2025.png` (painel: `f07_mapas_2012_2025`) |
| Figura 4.15 (UFs com IC95, 2025) | `figuras/*/f08_uf_incerteza.*` |
| Tabela 4.1 (grupos: participações, médias, contribuições) | `tabelas/grupos_2025.csv` |
| Tabela 4.2 (decomposição nacional por conceito) | `tabelas/decomposicoes_2025.csv` (perfil `figuras`, domínio `Brasil`) |
| Tabela B.1 (série nacional ETT 2012–2025) | `tabelas/decomposicoes_todos_anos.csv` (perfil `figuras`, renda `ETT`, `Brasil`) |
| Tabela B.2 (parcela dentro por UF, 2012/2025) | idem, cenários por UF |
| Tabela B.3 (perfil ampliado: 14+ e todas as idades) | idem, perfil `monografia` (conceitos `ETT` e `EDTPC`) |
| Nota de rodapé (sensibilidade `adjust` × `average`, 2025) | `sensibilidade_lonely/comparacao_adjust_average.csv` |

A legenda das tabelas B.1/B.2 no PDF menciona `resumo_todas_decomposicoes.csv`,
arquivo intermediário que não existe mais; a auditoria interna da época confirmou
que os valores provêm de `decomposicoes_todos_anos.csv` (ver
`resultados/auditoria_perdas_amostrais/relatorios/RELATORIO_AUDITORIA_PERDAS.md`).

## Pastas

- `figuras/`, `mapas/` — figuras f01–f10 e mapas f07 nos formatos PDF/PNG/SVG (300 dpi);
  perfis: `figuras` (universo principal 25–64 na força de trabalho) e `monografia`
  (perfil ampliado; f10 também está disponível nesse perfil).
- `tabelas/` — 44 CSVs: `decomposicoes_<ano>.csv` e consolidado `decomposicoes_todos_anos.csv`
  (Theil T e L, total/dentro/entre/participações, EP por Taylor, IC95, n, Kish, UPAs, avisos),
  `grupos_<ano>.csv` e `parcelas_intragrupo_*.csv`.
- `auditoria/` — 84 CSVs de auditoria por ano (zeros, cobertura, deflator, parquet,
  ocupações, diagnósticos de EP) e a verificação pós-correção da elegibilidade
  domiciliar (`etrpc_edtpc_2025/`).
- `sensibilidade_lonely/` — sensibilidade dos EPs à convenção de estratos com UPA
  única (`adjust` × `average`), sem alterar pontuais.
- `revisao_final/` — checagens automatizadas da revisão final (texto dos PDFs,
  margens, gráficos×CSV) e prévia panorâmica das 14 figuras.
- `logs/` — logs das execuções originais (`run_all`, `parcelas`, sensitividades).
- `auditoria_perdas_amostrais/` — auditoria de perdas amostrais (fluxo amostral,
  classificação de rendimentos, testes de consistência; `latex/TABELAS_APENDICE_B.tex`).
- `auditoria_etapa1/` — execução do pacote `R/auditoria_amostral/auditoria_etapa1/`
  (24/11/2026): tabelas consolidadas (`perdas`, `precisao`, `robustez`, `cobertura`,
  apêndices), 11 gráficos, versão "padrão monografia" dos mesmos graficos
  (`graficos_padrao_monografia/`), proveniência e `anuais.zip` (detalhe por ano).

Nenhuma estimativa foi alterada após a monografia; eventuais divergências entre
`outputs/` (nova execução sua) e `resultados/` devem ser reportadas como issue.
