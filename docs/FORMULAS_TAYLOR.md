# Matemática usada no estimador de Taylor

Defina os totais ponderados no grupo `g`: `Wg=Σ wi`, `Sg=Σ wi yi`, `Qg=Σ wi yi ln(yi)`, `Hg=Σ wi ln(yi)`, com `yi>0`. Totais agregados `W,S,Q,H` são as somas entre grupos. `mu=S/W` e `mug=Sg/Wg`.

**Theil T:** `T=Q/S-ln(S/W)`; `T_dentro=[Q-Σ Sg ln(Sg/Wg)]/S`; `T_entre=T-T_dentro`.

Para cada grupo `g`, a derivada de `T` em `(Wg,Sg,Qg,Hg)` é:
`(1/W, -Q/S^2-1/S, 1/S, 0)`.

A derivada de `T_dentro` é:
`(mug/S, -(ln(mug)+1+T_dentro)/S, 1/S, 0)`.

**Theil L:** `L=ln(S/W)-H/W`; `L_dentro=[Σ Wg ln(Sg/Wg)-H]/W`; `L_entre=L-L_dentro`.

Para cada grupo, a derivada de `L` é:
`(-1/W+H/W^2, 1/S, 0, -1/W)`.

A derivada de `L_dentro` é:
`((ln(mug)-1-L_dentro)/W, Wg/(W*Sg), 0, -1/W)`.

Para qualquer índice `I` e componente `I_dentro`, `share=100 I_dentro / I`, e o gradiente de share é `100*(G_dentro/I-I_dentro*G_total/I^2)`; a contribuição entre grupos é `100-share`.

Se `G` é a matriz dos gradientes das estatísticas alvo e `V_theta=Cov_est(totais HT)` considera estratos e UPAs, então `V_est(estatisticas) = G V_theta G^T` (primeira ordem). A raiz quadrada da diagonal dá os EPs; `CI = estimate ± 1,95996398454 × EP`. Para `I≈0` a participação não é definida. Grupos sem observações são indicados, jamais imputados com observações fictícias. Se a variância não for identificável, o EP é NA e o ponto é preservado.

## Parcelas intragrupo por grupo (abertura do componente `dentro`, 21/11/2026)

O componente `dentro` abre-se de forma exata em uma parcela por grupo:

**Theil T:** `C_g = s_g·T_g = (Q_g - S_g·ln(S_g/W_g))/S`, com `s_g=S_g/S` (participação de renda do grupo).

**Theil L:** `D_g = p_g·L_g = (W_g·ln(S_g/W_g) - H_g)/W`, com `p_g=W_g/W` (participação populacional).

Valem `Σ_g C_g = T_dentro` e `Σ_g D_g = L_dentro`; a soma dos gradientes das parcelas reproduz exatamente o gradiente de `T_dentro` (resp. `L_dentro`) acima — verificado por diferenças centrais e pela identidade das somas em `tests/test_parcelas_intragrupo.R`.

Gradiente de `C_g` em relação aos momentos `(W_m,S_m,Q_m,H_m)`:

- coordenadas próprias (`m=g`): `(mug/S, -(ln(mug)+1+C_g)/S, 1/S, 0)`;
- `S_m` dos demais grupos: `-C_g/S` (o denominador global `S` atinge todas as coordenadas `S`);
- demais coordenadas: `0`.

Gradiente de `D_g`:

- coordenadas próprias: `((ln(mug)-1-D_g)/W, W_g/(W·S_g), 0, -1/W)`;
- `W_m` dos demais grupos: `-D_g/W` (o denominador global `W` atinge todas as coordenadas `W`).

Analogamente ao share agregado, `parcela_grupo_pct = 100·C_g/T` (resp. `100·D_g/L`) usa o gradiente de razão `100·(G_C/I - C·G_I/I²)` e não é definida quando `I≤1e-12`. A estimativa por grupo (ponto, EP e IC95) é publicada por `taylor_group_parcels()` (R/03_theil_taylor.R), chamada pela execução isolada `parcelas_intragrupo.R`; o pipeline oficial `run.R` segue emitindo apenas total/dentro/entre/parcelas agregadas.
