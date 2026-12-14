# ETAPA 2: rendas, recortes, auditoria dos zeros e composicao domiciliar.
# Regra vinculante da nova versao: NA continua NA, zero/negativo vira NA.
# NAO se acrescentam constantes nem se imputam zeros a quem nao tem renda observada.
clean_income <- function(x) {
  y <- suppressWarnings(as.numeric(x))
  y[!is.finite(y) | y <= 0] <- NA_real_
  y
}

# Codigos categoricos podem chegar do Parquet como TEXTO com zero a esquerda
# ("01".."19"). A comparacao direta com inteiros descarta silenciosamente esses
# registros: foi a causa do bug de elegibilidade domiciliar (V2005) detectado
# em 21/11/2026 e documentado em docs/AUDITORIA_RENDIMENTOS_DOMICILIARES.md.
# Converte com alerta para codigos nao numericos; ausentes permanecem NA.
as_int_code <- function(x, varname) {
  if (is.numeric(x)) return(as.integer(x))
  v <- trimws(as.character(x))
  parsed <- suppressWarnings(as.integer(v))
  bad <- !is.na(v) & is.na(parsed)
  if (any(bad)) log_info("ALERTA: ", varname, " contem ", sum(bad),
      " codigo(s) nao numerico(s): ",
      paste(utils::head(unique(v[bad]), 8L), collapse = ", "))
  parsed
}

# Agregacao analitica APROVADA para as decomposicoes de ambos os perfis.
# V2010 (IBGE): 1 branca; 2 preta; 3 amarela; 4 parda; 5 indigena.
# Preservamos a categoria oficial (raca5) somente para auditoria, nao como
# particao alternativa nos resultados principais.
agrupar_raca <- function(v2010) {
  data.table::fcase(
    v2010 %in% c(1L, 3L), "Brancos",    # branca + amarela
    v2010 %in% c(2L, 4L), "Negros",     # preta + parda
    v2010 == 5L,          "Indigenas",  # categoria separada
    default = NA_character_
  )
}

# Junção defensiva dos fatores de deflação pela chave EXATA (Ano, Trimestre, UF).
# Recebe copias (NAO altera o Parquet, nem o data.table original recebido).
# Mesmo que read_year() ja tenha normalizado as chaves, esta funcao garante
# que chamadas isoladas de prepare_year() nao reintroduzam o erro de bmerge().
join_deflators_strict <- function(raw, deflators, year) {
  keys <- c("Ano", "Trimestre", "UF")
  assert_columns(raw, keys, paste("Microdados", year))
  assert_columns(deflators, c(keys, "CO2", "CO2e"), "Deflatores")
  d <- data.table::copy(data.table::as.data.table(raw))
  f <- data.table::copy(data.table::as.data.table(deflators))
  for (key in keys) {
    data.table::set(d, j = key,
      value = integer_key_strict(d[[key]], key, paste("Microdados", year)))
    data.table::set(f, j = key,
      value = integer_key_strict(f[[key]], key, "Deflatores"))
  }
  assert(all(d$Ano == as.integer(year)),
         paste("Microdados contem anos diferentes de", year))
  assert(all(d$Trimestre %in% 1:4) && all(d$UF %in% UF_CODES),
         paste("Microdados com trimestre/UF invalidos:", year))
  assert(all(f$Trimestre %in% 1:4) && all(f$UF %in% UF_CODES),
         "Deflatores com trimestre/UF invalidos.")
  assert(!anyDuplicated(f, by = keys),
         "Deflatores duplicados depois da normalizacao de Ano/Trimestre/UF.")
  # Contrato: a entrada de microdados ainda nao tem fatores aplicados.
  assert(!any(c("CO2", "CO2e") %in% names(d)),
         paste("Fatores CO2/CO2e ja presentes nos microdados de", year,
               "-- confira se os rendimentos nao foram deflacionados anteriormente."))
  log_info("Ano ", year, ": chave de deflator normalizada (",
           paste(vapply(d[, ..keys], typeof, character(1)), collapse = "/"),
           "); juntando por Ano, Trimestre e UF.")
  merged <- merge(d, f, by = keys, all.x = TRUE, sort = FALSE)
  assert(nrow(merged) == nrow(d),
         paste("Join de deflator mudou o numero de pessoas em", year))
  bad <- !all_positive(merged$CO2) | !all_positive(merged$CO2e)
  if (any(bad)) {
    missing <- unique(merged[which(bad), ..keys])
    info <- paste(utils::capture.output(print(utils::head(missing, 6L))),
                  collapse = " ")
    stop("Deflator ausente/invalido em ", year, " para ", nrow(missing),
         " combinacoes de ano/trimestre/UF. Exemplos: ", info,
         ". Nenhum fator 1 sera imputado.", call. = FALSE)
  }
  merged
}

prepare_year <- function(raw, deflators, cfg, year) {
  d <- data.table::copy(raw)
  orig_income <- c("VD4017", "VD4019", "VD4020", "VD4022", "VD5002")
  flags <- lapply(orig_income, function(v) {
    x <- as.numeric(d[[v]])
    flag <- paste0("flag_zero_original_", v)
    observed_zero <- is.finite(x) & x == 0
    earlier_zero <- if (flag %in% names(d)) as.logical(d[[flag]]) else rep(NA, nrow(d))
    data.table::data.table(ano = year, variavel = v,
       zero_no_parquet = sum(observed_zero),
       zero_original_flag = if (all(is.na(earlier_zero))) NA_integer_ else sum(earlier_zero, na.rm = TRUE),
       flag_original_completa = all(!is.na(earlier_zero)),
       negativos_no_parquet = sum(is.finite(x) & x < 0),
       NA_no_parquet = sum(is.na(x)))
  })
  zero_audit <- data.table::rbindlist(flags)
  # As chaves de ambos os lados sao convertidas e validadas antes da junção.
  # O erro de classe Ano character/integer do Parquet foi corrigido aqui.
  d <- join_deflators_strict(d, deflators, year)
  # Codigos categoricos textuais ("01".."19") viram inteiros ANTES de qualquer
  # comparacao numerica (bug de V2005; ver docs/AUDITORIA_RENDIMENTOS_DOMICILIARES.md).
  for (v in c("V2005","V2007","V2010","VD3004","VD4001","VD4007","V1022"))
    data.table::set(d, j = v, value = as_int_code(d[[v]], v))
  d[, peso := as.numeric(get(cfg$weight))]
  d[, idade := as.integer(V2009)]
  d[, elegivel_domicilio := V2005 %in% 1:16]
  d[, ETP := clean_income(VD4017) * CO2e]
  d[, ETT := clean_income(VD4020) * CO2e]
  d[, ETF := clean_income(VD4022) * CO2e]
  d[, EDTPC := clean_income(VD5002) * CO2e]
  # Explicitando a coluna logica no i do data.table.
  # d[!elegivel_domicilio, ...] passa a procurar um objeto externo nessa versao.
  d[elegivel_domicilio == FALSE, EDTPC := NA_real_]
  d[, trabalho_habitual := clean_income(VD4019) * CO2]
  # Identificacao do domicilio para NAO misturar moradores de domicilios distintos.
  kdom <- c("Ano", "Trimestre", "UF", "UPA", "V1008", "V1014")
  d[, id_dom := do.call(paste, c(.SD, sep = "_")), .SDcols = kdom]
  # Renda por morador: denominador inclui todos os moradores elegiveis.
  # Numerador soma rendas dos adultos investigados SOMENTE se todos os valores
  # pertinentes estiverem observados. Menores nao recebem renda ficticia zero.
  dom <- d[elegivel_domicilio == TRUE, {
    adulto <- !is.na(idade) & idade >= 14
    ok_idade <- !anyNA(idade)
    y_e <- ETT[adulto]
    y_h <- trabalho_habitual[adulto]
    .(n_elegiveis = .N, n_adultos = sum(adulto),
      ETRPC = if (!ok_idade || !sum(adulto) || anyNA(y_e)) NA_real_ else sum(y_e) / .N,
      HTRPC = if (!ok_idade || !sum(adulto) || anyNA(y_h)) NA_real_ else sum(y_h) / .N)
  }, by = id_dom]
  j <- match(d$id_dom, dom$id_dom)
  d[, ETRPC := dom$ETRPC[j]]
  d[, HTRPC := dom$HTRPC[j]]
  # Mesma regra para os conceitos domiciliares construidos.
  d[elegivel_domicilio == FALSE, `:=`(ETRPC = NA_real_, HTRPC = NA_real_)]
  # Raca/cor oficial: 1 branca, 2 preta, 3 amarela, 4 parda, 5 indigena.
  labels5 <- c("Branca", "Preta", "Amarela", "Parda", "Indigena")
  d[, raca5 := labels5[match(V2010, 1:5)]]
  # Particao FINAL: (brancos + amarelos), (pretos + pardos), (indigenas).
  d[, raca3 := agrupar_raca(V2010)]
  d[, sexo := data.table::fcase(V2007 == 1, "Homens", V2007 == 2, "Mulheres", default = NA_character_)]
  d[, faixa_etaria := as.character(cut(idade, breaks = c(25,35,45,55,65), right = FALSE,
                              labels = c("25-34 anos", "35-44 anos", "45-54 anos", "55-64 anos")))]
  d[, superior := data.table::fcase(VD3004 == 7, "Superior completo", VD3004 %in% 1:6,
                               "Sem superior completo", default = NA_character_)]
  # A VD4011 pode chegar como texto com dois digitos ("01", "06", "09").
  # A comparacao direta com 1:9 descartava todos esses trabalhadores.
  # Convertemos codigos oficiais em inteiros, sem transformar ausentes em zero.
  d[, VD4011_cod := suppressWarnings(as.integer(trimws(as.character(VD4011))))]
  cod_inesperados <- unique(as.character(d$VD4011[!is.na(d$VD4011) &
       is.na(d$VD4011_cod)]))
  if (length(cod_inesperados)) log_info("ALERTA: VD4011 contem codigos nao numericos: ",
       paste(utils::head(cod_inesperados, 8L), collapse = ", "))
  # Agregacao ANALITICA dos grupamentos ocupacionais oficiais do IBGE (VD4011):
  # 1-3 direcao/profissoes/tecnicos; 4/5/8 administracao/servicos/operacao;
  # 6/7/9 agropecuaria/oficios/ocupacoes elementares. NAO e uma classificacao
  # de escolaridade ou de "qualificacao"; codigos 10 e 11 ficam fora.
  d[, ocupacao := data.table::fcase(VD4011_cod %in% c(6L,7L,9L),
                   "Agropecuária, ofícios e ocupações elementares",
                   VD4011_cod %in% c(4L,5L,8L), "Administração, serviços e operação",
                   VD4011_cod %in% c(1L,2L,3L), "Direção, profissões e técnicos",
                   default = NA_character_)]
  # Posicao na ocupacao (VD4007, dicionario oficial IBGE — variaveis derivadas
  # da PNADC, p. 40): 1=Empregado, inclusive trabalhador domestico;
  # 2=Empregador; 3=Conta propria; 4=Trabalhador familiar auxiliar.
  # (Nao confundir com VD4008/VD4009, de classificacoes diferentes.)
  # Agrupamentos analiticos de posicao: 1=Assalariados; 2:3=Autonomos e
  # empregadores. O codigo 4 fica fora dos dominios; cobertura verificada em
  # outputs/revisao_final/auditoria (ver AUDITORIA_FINAL_14_FIGURAS.md, secao 3.5).
  d[, posicao := data.table::fcase(VD4007 == 1, "Assalariados", VD4007 %in% 2:3,
                     "Autônomos e empregadores", default = NA_character_)]
  d[, area := data.table::fcase(V1022 == 1, "Urbana", V1022 == 2, "Rural", default = NA_character_)]
  d[, uf_sigla := UF_LABELS[match(UF, UF_CODES)]]
  d[, regiao := region_from_uf(UF)]
  d[, dentro_forca := VD4001 %in% 1]
  # Amostra da comparacao do paper: corte etario e forca de trabalho.
  d[, universo_figuras := !is.na(idade) & idade >= 25 & idade <= 64 & dentro_forca]
  d[, universo_trabalho := !is.na(idade) & idade >= 14]
  d[, universo_domicilio := elegivel_domicilio]
  list(data = d, zeros = zero_audit)
}
