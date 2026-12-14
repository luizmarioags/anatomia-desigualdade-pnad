# ETAPA 1.2 - EXTRACAO ZIP -> TXT.
# Adaptacao do modulo original R/pipeline_desigualdade_novo_v1/02_descompactar_zip.R.
# Em relacao ao original: os checkpoints RDS de retomada foram substituidos por
# idempotencia simples (TXT existente com tamanho igual ao declarado no ZIP e
# reutilizado); a validacao de integridade do membro extraido e mantida.
# A extracao usa unzip() multiplataforma; em Windows, o helper extrair_buffer.ps1
# (leitura .NET com buffer de 16 MiB) e usado automaticamente quando disponivel,
# reproduzindo o comportamento do projeto original em redes lentas.
extrair_ano_base <- function(ctx, m) {
  nome <- gsub("\\\\", "/", m$txt_membro)
  if (grepl("(^/|^[A-Za-z]:|(^|/)\\.\\.(/|$))", nome)) stop("Caminho interno inseguro")
  dir <- file.path(ctx$txt, sprintf("%d_A%d", m$ano, m$visita)); dir.create(dir, recursive = TRUE, showWarnings = FALSE)
  f <- file.path(dir, nome)
  if (file.exists(f) && file.info(f)$size == m$txt_bytes) {
    message(sprintf("[%d] TXT ja extraido com tamanho validado; reutilizando.", m$ano)); return(f)
  }
  tmp <- paste0(f, ".partial_", ctx$run_id)
  if (file.exists(tmp)) unlink(tmp)
  ps1 <- file.path(ctx$code, "extrair_buffer.ps1")
  usou_ps <- FALSE
  if (.Platform$OS.type == "windows" && file.exists(ps1)) {
    rc <- suppressWarnings(system2("powershell.exe",
      c("-NoProfile", "-File", shQuote(ps1), "-ZipPath", shQuote(m$zip), "-Member", shQuote(m$txt_membro), "-Destination", shQuote(tmp))))
    usou_ps <- (rc == 0) && file.exists(tmp)
  }
  if (!usou_ps) utils::unzip(m$zip, files = m$txt_membro, exdir = paste0(tmp, "_dir"))
  if (usou_ps) {
    if (file.info(tmp)$size != m$txt_bytes) stop("Extracao incompleta; parcial preservado: ", tmp)
  } else {
    extraido <- file.path(paste0(tmp, "_dir"), nome)
    if (!file.exists(extraido) || file.info(extraido)$size != m$txt_bytes) stop("Extracao incompleta (unzip)")
    if (!file.rename(extraido, tmp)) stop("Falha ao mover TXT extraido")
    unlink(paste0(tmp, "_dir"), recursive = TRUE)
  }
  if (!file.rename(tmp, f)) stop("Publicacao TXT falhou: ", f)
  message(sprintf("[%d] TXT extraido (%.1f MB): %s", m$ano, m$txt_bytes / 2^20, f))
  f
}
