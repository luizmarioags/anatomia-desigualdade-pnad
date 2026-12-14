# Edite os caminhos apenas se a descoberta automatica nao encontrar os arquivos.
# Pasta dos scripts originais permanece intocada. O ZIP inclui copias das funcoes.
project_root <- "//storage6/usuarios/CGDTI/IpeaDataLab/projetos/Luiz_Bcadastro_Matheus/pnad_modular_package/TCC_PNAD_2026"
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
