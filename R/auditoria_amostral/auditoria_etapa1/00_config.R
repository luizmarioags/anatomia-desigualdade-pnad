# Edite os caminhos apenas se a descoberta automatica nao encontrar os arquivos.
# Copia integral do pacote Auditoria_Etapa1 usado na redacao da monografia; a
# unica alteracao e a resolucao de project_root, que neste repositorio publico
# aponta para a raiz do repositorio (ou para a arvore definida em PNAD_PROJETO)
# em vez do caminho de rede original. A pasta dos scripts analiticos originais
# permanece intocada; o pacote inclui copias proprias das funcoes.
.projeto_auto <- function() {
  env <- Sys.getenv("PNAD_PROJETO", unset = "")
  if (nzchar(env)) return(normalizePath(env, winslash = "/", mustWork = TRUE))
  r <- NULL
  for (f in sys.frames()) {
    if (exists("root", f, inherits = FALSE) && is.character(get("root", f, inherits = FALSE))) {
      r <- get("root", f, inherits = FALSE); break
    }
  }
  if (is.null(r)) {
    a <- grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)
    if (length(a)) r <- dirname(sub("^--file=", "", a[1]))
  }
  if (is.null(r)) return(normalizePath(getwd(), winslash = "/"))
  # Este pacote vive em R/auditoria_amostral/auditoria_etapa1/: tres niveis acima.
  normalizePath(file.path(r, "..", "..", ".."), winslash = "/", mustWork = FALSE)
}
project_root <- .projeto_auto()
# Informe a pasta que contem PNADC_2012_A1.parquet etc.; nao a raiz do projeto se forem distintas.
data_dir <- Sys.getenv("PNAD_DATA_DIR", unset = "")
# Informe o arquivo de deflatores CO2/CO2e usado na monografia, nao um arquivo novo.
deflator_file <- Sys.getenv("PNAD_DEFLATOR_FILE", unset = "")
years <- 2012:2025
# A1 em 2022 e intencional. Nao substituir por A5.
visits <- setNames(ifelse(2012:2025 %in% 2020:2021, 5L, 1L), 2012:2025)
# TRUE: baixar referencia independente do IBGE em diretorio novo por execucao.
# Exige internet e PNADcIBGE; falhas ficam registradas como inconclusivas.
verify_official <- TRUE
# TRUE: calcular Taylor tambem para a robustez racial em todos os dominios.
# FALSE: Taylor para cinco grupos no Brasil, estimativas pontuais nos demais dominios.
robust_taylor_all <- FALSE
# Reutilize o ajuste principal da monografia; mude apenas se o run.R original usar outro.
lonely_psu <- "adjust"
# Opcional: diretorio de saida (vazio = outputs/auditoria_etapa1/<execucao> na raiz).
output_dir <- ""
