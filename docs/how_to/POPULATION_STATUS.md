# How-to — Status de populacao (ativa vs provavel descontinuada)

Objetivo: deixar explicito se uma entidade continua sendo populada, sem perder o valor historico.

## Como calcular (heuristica)
1) Escolha um timestamp base:
- Preferir `updated_at` (quando existe e e bem preenchido).
- Caso contrario, `created_at`.
- Se a entidade tem timestamp “de negocio” mais adequado (ex.: `competency_at`), use como complemento, mas nao como unico sinal se for muito nulo.

2) Trate datas sentinela/invalidas (quando aplicavel)
- Se existirem valores extremos (ex.: `0001-...`, `8888-...`), **filtre** antes de calcular min/max.

3) Calcule o max:
- `max_ts = MAX(<timestamp_base>)`

## Classificacao (binaria, padrao)
- **ativa**: `max_ts` e recente (ex.: dentro de ~90 dias do “as-of” do snapshot).
- **provavel descontinuada**: `max_ts` esta muito antigo (meses/anos atras).

> Observacao: e heuristica. Tabelas com atualizacao rara podem exigir ajuste do limiar.

## Como registrar no doc
Formato padrao (igual em todas as entidades):
- `status de populacao (heuristica, base <TIMESTAMP>): **ativa** (max=YYYY-MM-DD)`
- `status de populacao (heuristica, base <TIMESTAMP>): **provavel descontinuada** (max=YYYY-MM-DD)`

Sempre incluir a nota:
- “para analises historicas, a tabela permanece util”.

