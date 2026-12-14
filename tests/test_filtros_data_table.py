#!/usr/bin/env python3
"""Auditoria textual preventiva de filtros data.table com NOT em coluna.

Nao substitui o parser R, mas flagra a regressao concreta que interrompeu
prepare_year() e correcoes futuras do mesmo padrao.
"""
from pathlib import Path
import re
root = Path(__file__).resolve().parents[1]
errors = []
for file in root.rglob('*.R'):
    if 'referencias' in file.parts:
        continue
    for number, line in enumerate(file.read_text(encoding='utf-8').splitlines(), 1):
        line = line.split('#', 1)[0]
        if re.search(r'\b\w+\[\s*!\s*[A-Za-z_][A-Za-z0-9_]*\s*,', line):
            errors.append(f'{file.relative_to(root)}:{number}: {line.strip()}')
if errors:
    raise SystemExit('Possiveis filtros ambiguos em data.table:\n' + '\n'.join(errors))
print('OK: nenhum filtro ambíguo [!coluna, ...] nos scripts R.')
