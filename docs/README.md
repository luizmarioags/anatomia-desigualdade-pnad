# Documentação metodológica

Notas de decisão, auditoria e correção herdadas do pipeline original da
monografia (`PNAD_Taylor_Repo`), preservadas como histórico metodológico e de
garantia de qualidade. Os textos são originais; caminhos absolutos eventualmente
citados referem-se ao ambiente de pesquisa original (unidade de rede do Ipea).

| Documento | Conteúdo |
|---|---|
| `DECISOES_METODOLOGICAS.md` | Decisões estruturais do motor (visitas, racas, universos, EPs) |
| `FORMULAS_TAYLOR.md` | Fórmulas dos gradientes e da variância por UPA/estrato (Apêndice A da monografia) |
| `ALTERACOES_METODOLOGICAS.md` | Alterações formais ao longo do projeto |
| `AUDITORIA_FINAL_14_FIGURAS.md` | Auditoria das 14 figuras (texto, margens, CSVs, testes) |
| `AUDITORIA_RENDIMENTOS_DOMICILIARES.md` | Auditoria ETRPC/EDTPC/HTRPC |
| `AUDITORIA_ETRPC_EDTPC_FINAL.md` | Verificação final das rendas domiciliares |
| `CORRECAO_BMERGE_2012.md` | Correção da junção de deflatores (chaves texto→integer) |
| `CORRECAO_EPOK_2026-11-19.md` | Correção do escopo `ep_ok` no diagnóstico |
| `FIX_ELEGIBILIDADE_2026-11-19.md` | Correção da elegibilidade domiciliar (V2005 textual) |
| `FIX_TESTE_SENSIBILIDADE_2026-11-19.md` | Correção do teste de sensibilidade lonely PSU |
| `DIAGNOSTICO_GRAFICOS_2026-11-19.md` | Diagnóstico dos gráficos após a 1ª execução |
| `DIAGNOSTICO_APOS_REPLOT_2026_11_19.md` | Diagnóstico após o replot |
| `DIAGNOSTICO_2025_E_POLITICA_LONELY.md` | Estratos com UPA única e política `adjust`/`fail` |
| `NOTA_COMPARACAO_SENSIBILIDADE_2025.md` | Comparativo `adjust` × `average` (2025) |
| `NOTA_DE_ATUALIZACAO_2022_RACAS.md` | Atualização racial de 2022 e a decisão de 3 grupos |
| `AUDITORIA_ZIPS.md` | Auditoria das fontes originais (ZIPs) |
| `EXECUCAO_E_DEBUG.md` | Notas operacionais de execução e depuração |
| `INSTRUCOES_REPRODUCAO.md` | Instruções de reprodução da entrega original (o README da raiz é a referência atual) |
| `RELATORIO_REVISAO_FINAL.md` | Relatório da revisão final de 21/11/2026 |
| `MANIFESTO_FONTES.json` | Proveniência dos ZIPs de código que originaram o pipeline |

A correspondência entre código e capítulo 3 da monografia está no README da
raiz; a correspondência entre outputs e o capítulo 4 está em
`resultados/README.md`.
