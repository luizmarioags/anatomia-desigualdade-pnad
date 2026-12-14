# Correção da parada por mudança nas estimativas pontuais

**Ocorrência:** `Error: ALERTA: mudanca nas estimativas PONTUAIS detectada!` ao executar `run_sensibilidade_lonely.R adjust 2025`.

## Explicação

O CSV principal em `outputs/tabelas/decomposicoes_todos_anos.csv` pode ter sido criado com uma **versão anterior** do projeto. Depois, o código de preparação foi corrigido: classificação da `VD4011`, logaritmo de rendas positivas menores que 1 e regras da renda domiciliar. Por isso, comparar todas as estimativas com esse CSV e exigir igualdade exata não é um teste isolado de `survey.lonely.psu`.

A escolha entre `fail`, `adjust` e `average` não modifica as estimativas pontuais quando as observações, pesos, conceitos e scripts são os mesmos; modifica a variância da estimativa. A mudança de valores de ETRPC e EDTPC já era conhecida e deve ser auditada como mudança de preparação dos dados, **não** atribuída a Taylor.

## O que mudou

- A comparação com o CSV principal permanece **obrigatoriamente registrada**, mas não aborta os cenários. Consultar `auditoria/comparacao_com_processamento_principal.csv` e `auditoria/resumo_diferencas_historicas.csv`.
- Cada rodada grava `auditoria/manifest_codigo.csv` com MD5 dos scripts e configuração.
- Após rodar os dois cenários, há comparação **estrita** entre `adjust` e `average`, desde que ambos tenham o mesmo manifesto e os mesmos anos. O arquivo é `outputs/sensibilidade_lonely/comparacao_adjust_average.csv`. Qualquer diferença pontual superior a 1e-8 nessa comparação é um **erro real**, que interrompe a verificação.
- A comparação **não valida automaticamente** se os dados estão de acordo com a metodologia, nem a adequação de `adjust` ou `average`; isso depende de verificar estratos de certeza, identificação de UPAs e regras de universo/renda.

## Como executar

No PowerShell, com o diretório atual na raiz do projeto:

```powershell
Rscript run_sensibilidade_lonely.R adjust 2025
Rscript run_sensibilidade_lonely.R average 2025
```

A execução de ambos os cenários preserva `outputs/tabelas` e `outputs/figuras` do processamento principal. Cada cenário grava arquivos em `outputs/sensibilidade_lonely/{adjust,average}`. **Não usar `run.R 2025` na pasta principal:** ele pode sobrescrever o consolidado de 2012-2025.

### Auditoria recomendada antes de escolher o estimador

1. Conferir a divergência pontual em `resumo_diferencas_historicas.csv`. Distinguir novas definições de renda de erros de programação.
2. Conferir a identidade pontual em `comparacao_adjust_average.csv`.
3. Comparar erros-padrão (inclusive ETT/Brasil/2025) e cobertura dos três grupos ocupacionais em ambos os cenários.
4. Documentar na monografia o tratamento de estratos unitários e eventuais diferenças das estimativas anteriores; não criar EP fictício.

**Validação disponível:** auditoria estática do repositório, estrutura dos arquivos e sintaxe revisada. Não foi possível rodar R nem acessar os Parquets da rede neste ambiente.
