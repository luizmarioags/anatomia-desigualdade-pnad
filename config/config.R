# CONFIGURACAO UNICA: altere apenas caminhos e anos antes de executar.
# Os Parquets originais NAO sao alterados nem recriados pelo motor analitico.
#
# ARVORE DE DADOS
#   Padrao (recomendado): pasta "dados" deste repositorio.
#     Parquets . . . dados/parquet_files/PNADC_YYYY_AX.parquet
#     Deflator  . . . dados/docs/deflator_PNADC_2025.xls
#   Variaveis de ambiente (opcionais):
#     PNAD_RAIZ        raiz da arvore de dados (padrao: <repo>/dados)
#     PNAD_DATA_SUBDIR subpasta dos Parquets dentro da raiz (padrao: parquet_files)
#     PNAD_DEFLATOR    caminho relativo do deflator dentro da raiz
#   Para apontar para a arvore original do projeto de pesquisa, por exemplo:
#     PNAD_RAIZ=".../TCC_PNAD_2026"
#     PNAD_DATA_SUBDIR="Data/Anual/Parquet Files"
#     PNAD_DEFLATOR="Data/Anual/Docs/deflator_PNADC_2025.xls"
.pnad_repo_padrao <- function() {
  r <- if (exists("repo", inherits = TRUE)) get("repo", inherits = TRUE) else NULL
  if (is.character(r) && length(r) == 1L && nzchar(r) && dir.exists(r))
    return(normalizePath(r, winslash = "/"))
  normalizePath(getwd(), winslash = "/")
}
config <- list(
  data_root = Sys.getenv("PNAD_RAIZ", unset = file.path(.pnad_repo_padrao(), "dados")),
  data_subdir = Sys.getenv("PNAD_DATA_SUBDIR", unset = "parquet_files"),
  deflator_relative = Sys.getenv("PNAD_DEFLATOR", unset = "docs/deflator_PNADC_2025.xls"),
  years = 2012:2025,
  # Politica definitiva: A5 APENAS em 2020 e 2021; A1 em 2022 (correcao de digitacao) e demais anos.
  visits = setNames(ifelse(2012:2025 %in% 2020:2021, 5L, 1L), 2012:2025),
  # Ambos os perfis usam a MESMA agregacao racial em tres grupos:
  # Brancos = brancos + amarelos; Negros = pretos + pardos; Indigenas = indigenas.
  # 'monografia': trabalho 14+ e domiciliar todos elegiveis (perfil ampliado da Tabela B.3).
  # 'figuras': 25-64 anos na forca de trabalho (universo principal das Figuras 4.1-4.15).
  profiles = c("monografia", "figuras"),
  weight = "V1032",
  stratification = "Estrato",
  psu = "UPA",
  ci_method = "normal",      # para seguir as legendas IC95% normais dos graficos
  lonely_psu = "adjust",      # nao fabricar EP quando variancia nao identificada
  price_year = 2025L,
  map_year = 2022L,         # mesma malha para mapas de 2012 e 2025
  map_local = "",          # opcional: arquivo sf GeoPackage/RDS/GeoJSON
  make_maps = TRUE,
  formats = c("PDF", "PNG", "SVG"),
  dpi = 300L,
  run_tests_first = TRUE
)
