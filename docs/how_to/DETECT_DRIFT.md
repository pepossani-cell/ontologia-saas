# How-to — Detectar e documentar drift (dados e semantica)

Drift aqui significa “mudanca relevante ao longo do tempo” que altera interpretacao, cobertura ou qualidade.

## Tipos de drift (checklist)
### 1) Drift de volume
- Contagem por mes (ou semana) muda de patamar (rollout, migração, descontinuacao).

### 2) Drift de dominio (enums / status)
- Novo `status` aparece (primeira aparicao).
- Um valor some (fim de vida) ou muda mix (participacao).

### 3) Drift de distribuicao (numericos)
- p50/p90/max mudam de escala (ex.: centavos vs reais; % 0–1 vs 0–100).
- Outliers passam a dominar (ruido, bug, input novo).

### 4) Drift de preenchimento
- Campo era quase sempre nulo e passa a ser preenchido (ou vice-versa).
- Campos “quase obrigatorios” mudam de comportamento.

### 5) Drift de relacionamento
- Match rate de FK muda (ex.: mais ids orfaos) ou cardinalidade muda.

### 6) Drift de semantica (o mais perigoso)
- O mesmo campo passa a significar outra coisa (ex.: `created_by`, `external_status`).
- Uma entidade passa a ser substituida por outra (ex.: `observations` → `annotations`).

## Padroes de query (Snowflake)
### Volume por mes
Use o timestamp mais natural para “nascimento” do registro (geralmente `created_at`):

```sql
SELECT DATE_TRUNC('month', created_at)::DATE AS month, COUNT(*)::NUMBER AS cnt
FROM <DB>.<SCHEMA>.<TABLE>
WHERE created_at IS NOT NULL
GROUP BY 1
ORDER BY month;
```

### Dominio por mes (primeira aparicao)
```sql
SELECT value, MIN(DATE_TRUNC('month', created_at)) AS first_month
FROM <TABLE>
GROUP BY 1
ORDER BY first_month, value;
```

### Distribuicao por mes (p50/p90)
```sql
SELECT DATE_TRUNC('month', created_at)::DATE AS month,
       APPROX_PERCENTILE(amount, 0.5) AS p50,
       APPROX_PERCENTILE(amount, 0.9) AS p90
FROM <TABLE>
WHERE amount IS NOT NULL
GROUP BY 1
ORDER BY month;
```

## Como registrar no doc de referencia
Recomendacao de formato (curto e rastreavel):
- **Primeira aparicao por valor** (para enums).
- **Mudancas relevantes** (2–5 bullets max).
- Se houver: **hipotese da causa** (rollout, bug, migracao), marcada como hipotese.

Se drift for cross-entidade (impacta varias tabelas), considere registrar tambem em `docs/drifts/` (se existir) ou como ADR.

