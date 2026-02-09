# TAG_RECEIVABLES_AGENDAS

Fonte: `capim_data.RESTRICTED.tag_receivables_agendas`  
Query canonica: `queries/origin/restricted_tag_receivables_agendas.sql`

## O que e
Agenda de recebiveis (por **clinica** e **data de vencimento**) com classificacao por `payment_scheme` (arranjo) e `status`.

**Nota**: a tabela e `RESTRICTED` porque contem campos sensiveis como `bank_account` e `doc_recipient`.

## Semantica (negocio <-> tecnico)
TL;DR (para agentes de IA):
- Se você quer **confirmado/liquidado**: use `status='settled'` + eixo `settlement_date`.
- Se você quer **presença/agenda (leading)**: use eixo `due_date` (inclui `status='total'`).
- `status='total'` **não** confirma liquidação; `total` com `amount=0` pode ser apenas **grade/estrutura sem valor** (sinal fraco).
- `RESTRICTED.TAG_RECEIVABLES_AGENDAS` é **snapshot** (último `optin_request_timestamp`); histórico/ever em `SOURCE_STAGING.SOURCE_TAG_RECEIVABLES_AGENDAS`.

- **TAG (confirmado — negocio)**: TAG e uma **Registradora de Recebiveis** (IOSMF) autorizada pelo Banco Central, usada para registro/consulta de recebiveis de cartao e suas liquidacoes.
- **Agenda de recebiveis (confirmado — negocio)**: mistura **extrato/realizado** do lojista-adquirente e tambem **previsao de liquidacao** (agenda).
- **Grao (observado)**: nao ha `id`. O melhor proxy de grao e por combinacao de campos:
  - `clinic_id`, `due_date`, `payment_scheme`, `status`, `is_capim_pos` (+ demais colunas quando preciso).
  - Mesmo assim existem **duplicatas exatas** (ver “Qualidade / armadilhas”).
- **Dimensoes ausentes (hipotese; precisa investigar)**:
  - na documentacao oficial da TAG, a “posição” inclui identificadores e subestruturas (ex.: chaves/UUIDs do ativo e das obrigações, datas de referência, e grupos como `settlementObligations`). Nesta tabela (tabular) não temos esses identificadores e estruturas — só um recorte agregado por `clinic_id × due_date × payment_scheme × status × ...`.
  - apesar disso, `debtor` funciona como **proxy operacional** de credenciadora/adquirente/subcredenciadora (“quem deve a UR”), mas não representa todos os atributos do modelo canônico da TAG para UR/obrigações.
- **Relacionamentos**:
  - `clinic_id` (com entidades de clinica, ex.: `CLINIC_DIM_V1`).
- **Timestamps**:
  - `due_date` (confirmado — negocio): data de vencimento do recebivel.
  - `settlement_date` (observado neste dataset): aparece preenchido para `status IN ('settled','rejected')` e é **sempre NULL** para `status='total'`.
    - uso prático: trate como eixo de **confirmado/estado** (não use como “agenda”); para agenda/presença use `due_date`.
    - nota: na API oficial da TAG há campos como `expectedSettlementDate` (prevista) e `dueDate` (vencimento). O mapeamento fino para este dataset depende da ingestão; ver `https://docs.taginfraestrutura.com.br/reference/dicionario-de-dados-de-posicao-de-agenda`.
  - `optin_request_timestamp` (hipotese — negocio; observado como particionador): pode ser a data em que a clinica permitiu/solicitou o opt-in para consulta da agenda.
    - (observado) em `SOURCE_STAGING.SOURCE_TAG_RECEIVABLES_AGENDAS` esse campo varia e aparece como “fatias” (snapshots) com volumes grandes por timestamp.
    - (observado) a `RESTRICTED.TAG_RECEIVABLES_AGENDAS` e **exatamente** a fatia mais recente: `SOURCE_TAG_RECEIVABLES_AGENDAS` filtrada por `optin_request_timestamp = MAX(optin_request_timestamp)` (max=**2026-01-09 13:39:02**).
    - recomendacao: para **analise historica**, usar `SOURCE_STAGING.SOURCE_TAG_RECEIVABLES_AGENDAS`; para “estado atual/as-of”, usar esta `RESTRICTED.TAG_RECEIVABLES_AGENDAS`.

### Opt-in (canônico no DLT) — `OPTIN_REQUESTS`
O tabular (`SOURCE_STAGING` / `RESTRICTED`) tem o campo `optin_request_timestamp`, mas ele se comporta como **particionador de fatias** (snapshots) e **não é** a melhor fonte para “primeiro opt-in” em análises temporais.

Para análises de coorte/“antes vs depois do opt-in”, usar o DLT:
- **Tabela**: `DLT_DATA.TAG.OPTIN_REQUESTS`
- **Timestamp**: `optin_response:createdAt` (no JSON)
- **Primeiro opt-in por clínica (âncora)**: `MIN(optin_response:createdAt)` por `clinic_id`

Observações empíricas (úteis para guardrails):
- `OPTIN_REQUESTS` modela um **Grant** de consentimento do lojista (assetHolder) para a **Capim** consultar a agenda (beneficiary/requester frequentemente = `40634135000123`).
- Não é um opt-in “por credenciadora”; use como **âncora temporal de observabilidade** (início do acesso/consulta) e não como explicação causal de cada `debtor`.
- Opt-ins podem expirar/ser renovados; em diagnósticos, a âncora mais estável costuma ser o **primeiro opt-in**.
- **Status (observado)**:
  - `settled`: linhas “liquidadas” (sempre com `settlement_date`, `doc_recipient` preenchidos; `bank_account` quase sempre preenchido).
  - `total` (confirmado — negocio): linhas de **posicao/agenda aberta** (previsao/estoque de recebiveis), nao necessariamente um “previsto 1:1” para cada linha `settled`.
    - (observado) `settlement_date`, `doc_recipient`, `bank_account` ficam nulos e `amount` frequentemente 0, sugerindo um “modo” diferente de linha.
  - `rejected`: raro; aparece com `settlement_date` preenchido. Interpretação operacional: existe um registro/obrigação associada à data, mas a liquidação foi rejeitada (não é “liquidado”).
- **`payment_scheme` (confirmado — fonte externa TAG)**: siglas de **arranjos de pagamento**. Exemplos:
  - `MCC` = Mastercard Cartao de Credito; `MCD` = Mastercard Cartao de Debito
  - `VCC` = Visa Cartao de Credito; `VCD` = Visa Cartao de Debito
  - `ECC` = Elo Cartao de Credito; `ECD` = Elo Cartao de Debito
- **`is_capim_pos` (confirmado — negocio; semantica fina pendente)**: indica que o recebivel esta associado ao **POS Capim**.
  - (investigar) se a flag marca **a clinica** (usa POS Capim em algum grau) ou o **arranjo/domicilio** especifico da maquininha Capim (pois uma clinica pode ter N adquirentes/maquininhas).
  - (observado) em **63,20%** das clinicas a flag aparece como `TRUE` e `FALSE` dentro da mesma clinica, sugerindo que e **por recebivel/arranjo**, nao apenas “propriedade da clinica”.
  - (observado) nesta base, `is_capim_pos=TRUE` ocorre com **apenas 1** `debtor` (**40634135000123**), e **100%** das linhas desse `debtor` tem `is_capim_pos=TRUE` (21.328 linhas, 1.004 clinicas).
- **`bank_account` (confirmado — negocio)**: conta da clinica (domicilio bancario).
- **`doc_recipient` (confirmado — negocio; com incerteza de interpretacao fina)**: documento do recebedor / **beneficiario efetivo da liquidacao**.
  - ainda ha incerteza se representa estritamente “beneficiario final” em casos de cessao/garantia, ou se e um proxy do “domicilio/recebedor operacional” na agenda.
- **`asset_holder` (confirmado — negocio; refinado por dados)**: dono/titular do recebivel pode nao ser a clinica (pode ter sido cedido/vendido, usado para pagar dividas, etc.).
  - (observado) o campo e sempre **numerico** com tamanho **11–14** (cara de CPF/CNPJ) e, para `STATUS='settled'`, e **constante por clinica** (0% das clinicas com >1 valor).
- **`debtor` (confirmado — dados; com dicionario)**: CNPJ (14 digitos) do **devedor do recebivel** (na pratica, credenciadora/adquirente/subcredenciadora que “deve” a UR).
  - (observado) e sempre **numerico**, tamanho **14** (cara de CNPJ), com baixa cardinalidade: `settled` tem **33** distintos; `total` tem **42**.
  - (observado) e possivel mapear `debtor` → nome via `CAPIM_DATA.SOURCE_STAGING.SOURCE_RECEIVABLE_DEBTORS` (join por `SOURCE_RECEIVABLE_DEBTORS.cnpj`), com cobertura de **90,91%** dos `debtor` distintos (40/44).
- **Campos sensiveis**:
  - `bank_account`, `doc_recipient` (nao expor valores).

## Hipoteses levantadas nos dados (para guiar proxima rodada)
- **`settlement_date` vs `due_date`**:
  - (observado) em `STATUS='settled'`, **97,76%** das linhas tem `settlement_date = due_date`.
  - (observado) em **1,98%** `settlement_date < due_date` (compativel com antecipacao).
  - hipotese (AI-safe): `due_date` se comporta como **vencimento original**; `settlement_date` é a data reportada no **modo `settled`** (e também pode aparecer em `rejected`), e costuma coincidir com `due_date`.
    - quando `settlement_date < due_date`, isso é compatível com antecipação (mas depende da semântica fina da ingestão; ver doc oficial da TAG).
- **`total` nao casa com `settled` no mesmo grao**:
  - (observado) ao agrupar por (`clinic_id`,`due_date`,`payment_scheme`,`is_capim_pos`), apenas **2,03%** das chaves com `total` tambem tem `settled`.
  - (observado) ao fazer join de `settled`→`total` na mesma chave, **97,68%** das linhas `settled` nao encontram linha `total`.
  - hipotese: `total` representa **agenda/previsao (nao liquidada / grade)** em um grao ou janela diferente, nao um “previsto” 1:1 para cada linha liquidada.
  - (observado) `total` tem **10,79%** das linhas com `amount > 0` (4.085 / 37.845); desses casos, existem tanto `due_date` no passado (1.749 com `due_date < 2026-01-22`) quanto no futuro (2.336 com `due_date >= 2026-01-22`).
  - (observado) quando `total` existe na **mesma chave** de `settled` ao incluir `debtor` (chave: `clinic_id,due_date,payment_scheme,debtor,is_capim_pos`), o valor agregado bate quase sempre:
    - overlap pequeno: **1,71%** das chaves com `total` tambem tem `settled` (647 chaves)
    - dentro do overlap: **91,65%** bate exatamente `SUM(settled.amount) = SUM(total.amount)` (P90 diff absoluto = 0)
- **Cessao/alteracao de recebedor/domicilio** (coerente com o negocio que voce descreveu):
  - (observado, apenas `settled`) **57,37%** das clinicas tem >1 `doc_recipient`, **52,51%** tem >1 `bank_account`, e **58,06%** tem >1 `debtor`.
  - hipotese: variacao reflete cessao/venda do recebivel, mudanca de domicilio bancario, ou multipla-credenciacao.

## Limitações importantes (tabular) vs dinâmica real (DLT)

Esta tabela tabular (`CAPIM_DATA.RESTRICTED.TAG_RECEIVABLES_AGENDAS`) **não modela** a estrutura canônica "posição de agenda" (header → obrigações → liquidações).

### Fragilidades da fonte tabular

| Fragilidade | Impacto | Evidência empírica |
|---|---|---|
| **Snapshot único** | Não permite análise temporal/cohort | `optin_request_timestamp` é constante (1 valor) |
| **Sem `unique_id`** | Não permite rastrear URs ao longo do tempo | Não há chave estável para costura |
| **Sem hierarquia obrigação→liquidação** | Não captura dinâmica de antecipação correta | `settlement_date` no tabular pode não refletir o nível correto |
| **Grão inconsistente** | Duplicatas exatas (0,17%) | Precisa dedupe por todas as colunas |
| **Mapeamento de datas incerto** | `settlement_date` pode não = `settlementDate` da API | Ver doc oficial TAG |
| **Opt-in tabular vs opt-in real** | Pode induzir coortes erradas | Para “primeiro opt-in”, preferir `DLT_DATA.TAG.OPTIN_REQUESTS` (`optin_response:createdAt`) |

### O que esta tabela NÃO permite investigar

1. **Drift/re-emissão de identificadores** — sem `unique_id`/`key`
2. **"Sumiço" de ativos por load** — é snapshot único
3. **Reassociação de obrigações** — sem grafo `settlementObligations[]`
4. **Presença intermitente ("some e volta")** — sem múltiplos loads
5. **Semântica correta de antecipação** — `expectedSettlementDate` no nível de obrigação não existe

### Evidências empíricas (DLT) que esta tabela não consegue representar

Fonte: `queries/audit/tag_payfac_pos/` (queries promovidas).

| Query | Achado |
|---|---|
| `semantics__temporal_axes_v1.sql` | Antecipação aparece como `settlement_date < due_date`, concentrada em `Free`; a "data que anda" é `expected_settlement_date` no nível de **obrigação** (não header) |
| `grain__key_vs_unique_id_temporal_v1.sql` | `unique_id → key`: ~0% multi-mapping (estável); `key → unique_id`: ~20% (drifta) |
| `diagnostics__load_jaccard_payfac_v1.sql` | Jaccard de unique_ids entre loads: 60-78% (há nascimento/morte dinâmica de URs) |
| `fingerprint__obligation_structural_v1.sql` | ~20% dos fingerprints aparecem em múltiplos `unique_id` na janela (rearranjo) |

### Quando usar esta tabela (guardrails)

| Caso de uso | OK? | Nota |
|---|---|---|
| Monitoring rápido ("snapshot atual") | ✅ | Com guardrails de `status` |
| Leading signal por `due_date` | ⚠️ | `total + amount=0` é sinal fraco |
| Análise de antecipação | ❌ | Use DLT |
| Costura temporal de URs | ❌ | Use DLT (view enriquecida) |
| Análise Payfac × TAG (robusta) | ❌ | Use view `DLT_TAG_RECEIVABLES_ENRICHED_V1` |

### Regra prática

- Use esta tabela tabular para **monitoring/leading signals** (com guardrails),
- e use o DLT (`DLT_DATA.TAG.*`) ou a view enriquecida para qualquer conclusão sobre **semântica de datas** e **mutações ao longo do tempo**.


## Dicionario de `debtor` (credenciadora/adquirente)
Existe um dicionario de devedores em `CAPIM_DATA.SOURCE_STAGING.SOURCE_RECEIVABLE_DEBTORS`:
- chaves: `cnpj` (CNPJ do debtor), `debtor_name` (nome)

Top exemplos (por volume nesta tabela):
- `18727053000174` → `PAGAR.ME PAGAMENTOS S.A.`
- `16501555000157` → `STONE PAGAMENTOS S.A.`
- `08561701000101` → `PAGSEGURO INTERNET S/A (Matriz)`
- `01425787000104` → `Redecard S.A`
- `01027058000191` → `Cielo S.A`
- `10440482000154` → `Getnet Adquirência e Serviços para Meios de Pagamentos S.A.`

Observacao:
- o `debtor` **40634135000123** (100% `is_capim_pos=TRUE`) nao aparece no dicionario (na amostra atual do `SOURCE_RECEIVABLE_DEBTORS`).
  - alternativa (fonte publica): razao social **CAPIM TECNOLOGIA E SERVICOS LTDA** (CNPJ.ws: `https://publica.cnpj.ws/cnpj/40634135000123`).

Mapeamento interno (fallback) recomendado:

- `40634135000123` → **CAPIM TECNOLOGIA E SERVICOS LTDA** (tratar como “Capim” quando aparecer como `debtor`).

## View recomendada (enriquecida)
Para consumo analitico (especialmente em historico), usar a view:
- `CAPIM_DATA_DEV.POSSANI_SANDBOX.SOURCE_TAG_RECEIVABLES_AGENDAS_ENRICHED_V1`
- DDL: `queries/views/create_view_source_tag_receivables_agendas_enriched_v1.sql`

Ela adiciona:
- `debtor_name_enriched` (nome da credenciadora/adquirente; via `SOURCE_RECEIVABLE_DEBTORS` e fallback para Capim)
- `is_latest_snapshot` (marca a fatia mais recente por `optin_request_timestamp`)

## Upstream / Downstream
- **Upstream (confirmado — negocio)**: agenda/URs originadas no ecossistema de registro de recebiveis (TAG).
  - **Upstream (tecnico)**: `CAPIM_DATA.SOURCE_STAGING.SOURCE_TAG_RECEIVABLES_AGENDAS` (historico particionado por `optin_request_timestamp`); esta tabela `RESTRICTED` e o snapshot mais recente.
- **Downstream (hipotese)**: conciliacao de recebiveis / controles de liquidez; potencialmente cruza com entidades de pagamentos (`PAYMENT_STATEMENTS`, `PAYFAC_TRANSACTIONS`, etc.).

## Referencias externas (TAG)
- Site/visao geral (o que e registradora, UR, etc.): `https://www.taginfraestrutura.com.br/`
- Recebiveis de cartao (visao de negocio): `https://www.taginfraestrutura.com.br/recebiveis-cartao`
- Lista de arranjos de pagamento (siglas): `https://docs.taginfraestrutura.com.br/docs/lista-de-arranjos-de-pagamentos`
- Dicionário de dados (posição de agenda): `https://docs.taginfraestrutura.com.br/reference/dicionario-de-dados-de-posicao-de-agenda`

## Schema
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---|
| DUE_DATE | DATE | YES | 1 |
| SETTLEMENT_DATE | DATE | YES | 2 |
| CLINIC_ID | NUMBER | YES | 3 |
| PAYMENT_SCHEME | TEXT | YES | 4 |
| AMOUNT | NUMBER | YES | 5 |
| STATUS | TEXT | YES | 6 |
| ASSET_HOLDER | TEXT | YES | 7 |
| DEBTOR | TEXT | YES | 8 |
| IS_CAPIM_POS | BOOLEAN | YES | 9 |
| BANK_ACCOUNT | TEXT | YES | 10 |
| DOC_RECIPIENT | TEXT | YES | 11 |
| OPTIN_REQUEST_TIMESTAMP | TIMESTAMP_NTZ | YES | 12 |

## Dicionario por coluna (com guardrails)
Objetivo: explicitar **o que cada coluna representa** e como usar em analise (sem inferir alem do dado).

### DUE_DATE
- **Significado**: data de **vencimento** do recebivel / agenda (eixo temporal mais natural para "agenda por mes").
- **Como usar**: para medir **presenca/agenda** no mes (inclui `status='total'`).
- **Armadilha**: `due_date` nao implica "liquidado no mes"; pode haver agenda sem liquidacao.

### SETTLEMENT_DATE
- **Significado (observado)**: data associada ao **modo `settled`** (liquidado/realizado) e, em `settled`, costuma coincidir com `due_date` (observado ~98%).
- **Nota (fonte externa TAG)**: na API da TAG aparecem os conceitos `dueDate` (vencimento original) e `expectedSettlementDate` (data prevista de liquidação). Ver: `https://docs.taginfraestrutura.com.br/reference/dicionario-de-dados-de-posicao-de-agenda`
- **Como usar**: para medir **confirmado** quando `status='settled'` (e tratar `rejected` separadamente como “não liquidou”).
- **Evidência (teste no Snowflake)**:
  - `status='settled'`: `settlement_date` 0% nulo (RESTRICTED e SOURCE_STAGING)
  - `status='total'`: `settlement_date` 100% nulo (RESTRICTED e SOURCE_STAGING)
  - `status='rejected'`: `settlement_date` pode existir (raro)

### CLINIC_ID
- **Significado**: chave da clinica (join principal com dimensoes de clinica).
- **Como usar**: agregacoes por clinica / clinic-month.
- **Armadilha**: a flag `is_capim_pos` e **por linha/arranjo**, nao assumir "propriedade da clinica".

### PAYMENT_SCHEME
- **Significado**: sigla do **arranjo de pagamento** (ex.: MCC/VCC/MCD/VCD/ECC/ECD).
- **Como usar**: segmentacao por credito vs debito (quando o arranjo suportar inferencia).
- **Armadilha**: nao confundir com "produto"; e um codigo de arranjo (ver referencias externas).

### AMOUNT
- **Significado**: valor do recebivel/agregado no grao da linha.
- **Escala (observado)**: forte indicio de **centavos** (especialmente em `settled`).
- **Armadilha**: em `status='total'` ha muita massa com `amount=0` (grade/projecao/placeholder).

### Interpretação de `status='total'` com `amount=0` (o “grid”)
Contexto:
- `status='total'` neste dataset é um modo de **posição/agenda** (leading signal), e não confirmação de liquidação.
- (observado) `amount=0` é muito frequente em `total`, sugerindo que a ingestão materializa uma “grade” por `due_date × payment_scheme × ...`.

Interpretação mínima (segura):
- Trate `total + amount=0` como **“posição retornada sem valor constituído”** naquele ponto da grade (não como “caixa”).
- Isso é consistente com a doc oficial da TAG de “posição de agenda”, onde os campos de valor (ex.: `totalAmount`) representam o “valor constituído total do ativo” e podem ser 0 quando não há valor constituído naquele recorte: `https://docs.taginfraestrutura.com.br/reference/dicionario-de-dados-de-posicao-de-agenda`

Como usar (guardrail prático):
- Para “presença TAG por vencimento (due)”, sempre separar:
  - **`total` com valor** (`amount>0`) = leading signal com agenda monetária
  - **`total` grid** (`amount=0`) = sinal fraco (estrutura sem valor)
- Nunca interpretar `total grid` como “não houve vendas” nem como “sem recebíveis”; no máximo: “não há valor constituído reportado nesse recorte”.

### STATUS
- **Dominios (observado)**: `settled`, `total`, `rejected` (rarissimo).
- **Como usar**:
  - `settled`: proxy de **liquidado/realizado** (confirmacao; “ja aconteceu”). Use com `settlement_date`.
  - `total`: proxy de **agenda/posicao aberta** (sinal antecipado; “planejado/estoque”). Nao e 1:1 com `settled`.
  - regra pratica: use `settled` para confirmar e `total` como “leading signal” (nao conclusivo).

### ASSET_HOLDER
- **Significado**: titular/dono do recebivel (pode nao ser a clinica; cessao/garantias).
- **Como usar**: diagnostico de cessao/alteracao de titularidade (quando fizer sentido).
- **Armadilha**: nao assumir que e sempre o CNPJ da clinica.

### DEBTOR
- **Significado**: CNPJ do "devedor" da UR/recebivel (na pratica, credenciadora/adquirente/subcred que deve a UR).
- **Como usar**: principal eixo para detectar **multipla credenciacao / divide balcao** (TAG-first).
- **Join recomendado**: `CAPIM_DATA.SOURCE_STAGING.SOURCE_RECEIVABLE_DEBTORS` (cnpj -> nome).

### IS_CAPIM_POS
- **Significado**: indica associacao do recebivel ao **POS Capim**.
- **Como usar**: para separar "Capim POS" vs "nao Capim" dentro da TAG (lembrando que a clinica pode ter ambos).
- **Armadilha**: aparece `TRUE` e `FALSE` dentro da mesma clinica (observado), sugerindo granularidade por arranjo/linha.

### BANK_ACCOUNT
- **Significado**: conta/domicilio bancario associado a liquidacao/agenda.
- **Sensivel**: nao expor valores.
- **Armadilha**: pode variar no tempo (mudanca de domicilio / cessao / configuracao).

### DOC_RECIPIENT
- **Significado**: documento do recebedor/beneficiario efetivo da liquidacao (interpretacao fina pode variar com cessao).
- **Sensivel**: nao expor valores.
- **Armadilha**: pode variar no tempo e nao equivale necessariamente ao CNPJ da clinica.

### OPTIN_REQUEST_TIMESTAMP
- **Significado (observado)**: timestamp que particiona "fatias/snapshots" de coleta/consulta da agenda.
- **Como usar**:
  - historico: em `SOURCE_STAGING`, analisar por fatia (`optin_request_timestamp`) se necessario.
  - snapshot: `RESTRICTED.TAG_RECEIVABLES_AGENDAS` tende a ser a **fatia mais recente** (max timestamp).

### Regra pratica de leitura temporal (TL;DR)
Ver o TL;DR no topo da seção **“Semantica (negocio <-> tecnico)”** (evita duplicação e mantém a fonte única).

## Visao geral
- linhas: **86.287**
- clinicas distintas (`clinic_id`): **1.182**
- janela `due_date`: **1753-01-01** -> **2029-09-06**
  - **anomalia**: existe **1** linha com `due_date = 1753-01-01` (provavel data sentinela)
- janela `settlement_date`: **2021-06-29** -> **2026-01-12**
- `optin_request_timestamp`:
  - min=max=**2026-01-09 13:39:02** (constante → forte indicio de snapshot)

- status de populacao (heuristica, base `SETTLEMENT_DATE`): **ativa** (max=2026-01-12)

## Perfil por coluna (nulos)
| column | null_count | null_pct |
|---|---|---|
| due_date | 0 | 0,00 |
| settlement_date | 37.845 | 43,86 |
| clinic_id | 0 | 0,00 |
| payment_scheme | 0 | 0,00 |
| amount | 0 | 0,00 |
| status | 0 | 0,00 |
| asset_holder | 0 | 0,00 |
| debtor | 0 | 0,00 |
| is_capim_pos | 0 | 0,00 |
| bank_account | 41.250 | 47,80 |
| doc_recipient | 37.845 | 43,86 |
| optin_request_timestamp | 0 | 0,00 |

## Dominios
### STATUS
| VALUE | CNT | PCT |
|---|---:|---:|
| settled | 48.433 | 56,13 |
| total | 37.845 | 43,86 |
| rejected | 9 | 0,01 |

### IS_CAPIM_POS
| VALUE | CNT | PCT |
|---|---:|---:|
| False | 64.959 | 75,28 |
| True | 21.328 | 24,72 |

### PAYMENT_SCHEME (top 15)
| VALUE | CNT | PCT |
|---|---:|---:|
| MCC | 32.293 | 37,43 |
| VCC | 23.240 | 26,93 |
| MCD | 7.939 | 9,20 |
| VCD | 7.614 | 8,82 |
| ECC | 5.936 | 6,88 |
| ECD | 4.319 | 5,01 |
| ACC | 2.320 | 2,69 |
| HCC | 2.065 | 2,39 |
| HCD | 104 | 0,12 |
| CBC | 55 | 0,06 |
| JCC | 54 | 0,06 |
| DCC | 53 | 0,06 |
| DBC | 50 | 0,06 |
| CBD | 35 | 0,04 |
| FRC | 18 | 0,02 |

## Amounts
### AMOUNT (raw)
Inferencia de escala: os valores sao inteiros e **provavelmente estao em centavos**.

Evidencia (observado):
- em `STATUS='settled'`, apenas **17,89%** das linhas tem `MOD(amount, 100) = 0` (i.e., nao sao “valores inteiros em reais” na maioria).
- em `STATUS='total'`, **89,54%** tem `MOD(amount, 100) = 0`, mas isso e puxado por `amount=0` (linhas “total”).

| MIN | MAX | AVG | P50* | P90* | P99* | ZERO | NEGATIVE |
|---:|---:|---:|---:|---:|---:|---:|---:|
| 0 | 12.253.600 | 39.156,93 | 10.537,57 | 93.845,67 | 467.540,25 | 34.631 | 0 |

\* percentis calculados via `APPROX_PERCENTILE` (podem aparecer com casas decimais mesmo quando o dado e inteiro).

### AMOUNT por STATUS (sinal forte de “grid/projecao”)
- `total`: **89,21%** das linhas tem `amount = 0`.
- `settled`: **1,80%** das linhas tem `amount = 0`.

## Drift temporal
### Volume por mes (base `DUE_DATE`, top 15 meses por volume)
| MONTH | CNT |
|---|---:|
| 2025-12-01 | 15.017 |
| 2025-10-01 | 14.720 |
| 2025-11-01 | 8.561 |
| 2026-01-01 | 3.948 |
| 2025-09-01 | 3.671 |
| 2025-08-01 | 2.119 |
| 2025-07-01 | 1.575 |
| 2025-01-01 | 1.499 |
| 2025-03-01 | 1.467 |
| 2025-02-01 | 1.421 |
| 2024-10-01 | 1.412 |
| 2024-11-01 | 1.372 |
| 2025-04-01 | 1.368 |
| 2024-07-01 | 1.311 |
| 2024-12-01 | 1.309 |

### Volume de liquidados por mes (base `SETTLEMENT_DATE`, apenas `STATUS='settled'`)
Sinal de crescimento forte em 2024–2025 (com pico em 2025-12) e queda a partir de 2026-01 (dados mais recentes).

## Qualidade / armadilhas
- **Duplicatas exatas**:
  - agrupando por **todas as colunas** (12 campos), existem **139** grupos duplicados, totalizando **149** linhas “extras” (0,17% do volume).
  - recomendacao: quando consumir, deduplicar por todas as colunas (e manter 1 linha arbitraria) se a analise exigir unicidade.
- **`STATUS='total'` e um “modo” diferente de linha**:
  - `settlement_date`, `doc_recipient`, `bank_account` sempre nulos
  - `amount` frequentemente 0 (provavel grade/projecao/placeholder por data×scheme)

