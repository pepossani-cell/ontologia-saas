# DLT × TAG — Consolidação Técnica

**Documento vivo**: consolida aprendizados empíricos e hipóteses sobre **DLT_DATA.TAG** e **conceitos operacionais da TAG**, atualizado conforme novas descobertas.

## Histórico de atualizações

| Data | Autor/Contexto | Mudanças |
|---|---|---|
| 2026-01-29 | Investigação inicial DLT | Primeira versão consolidada (grão, identidade, dinâmica temporal, miopia) |
| 2026-02-03 | Promoção para doc oficial | Ajustes de formato, remoção de disclaimer transitório |

---

## Aprofundamento sobre ciclo de vida da UR e suas mutações

### Unicidade e ciclo de vida de uma UR

- a Unidade de Recebível (UR) não deve ser confundida com uma transação isolada de cartão. 
- é um ativo financeiro agregador. Sua existência jurídica e técnica nasce no momento em que a instituição credenciadora ou subcredenciadora realiza o registro na entidade registradora, consolidando transações que compartilham características idênticas.
- o "nascimento" de uma UR ocorre através de um protocolo de registro que deve ser efetuado até o dia útil subsequente à realização das transações comerciais. 
- para que uma UR seja criada, o sistema de registro verifica a combinação de quatro chaves fundamentais que definem sua unicidade. 
- se múltiplas transações de venda ocorrerem e possuírem exatamente os mesmos quatro atributos, elas não criarão múltiplas URs, mas sim incrementarão o valor de uma única UR já existente para aquela chave.
- a partir dessa combinação, as registradoras geram uma Chave da UR (key), um identificador único que acompanhará o ativo durante todo o seu ciclo de vida

#### As quatro chaves fundamentais de uma UR
- Identificador do Usuário Final: CNPJ (completo) ou CPF do estabelecimento comercial ou prestador de serviço --> vincula a titularidade original do crédito ao originador da venda.
- Instituição Credenciadora: Identificação da adquirente ou subcredenciadora responsável pela captura (ex: Cielo, Stone) --> define a entidade que detém a obrigação de liquidar o valor na data devida.
- Arranjo de Pagamento: Combinação específica de bandeira (Visa, Mastercard) e modalidade (débito, crédito) --> Caracteriza o risco do arranjo e as regras de liquidação impostas pela bandeira.
- Data de Liquidação: a data exata (D+N) em que o recurso deve ser disponibilizado ao detentor do direito --> determina o vencimento do ativo e o fluxo de caixa esperado pelo lojista ou financiador.

#### Interpretação de negócio/financeira
- o nascimento da UR representa a transformação de uma expectativa de receita de vendas em um ativo circulante registrável e negociável.
- para o lojista, a UR é a "moeda de troca" para capital de giro. 
- para a credenciadora, é uma obrigação de pagamento futura que deve ser reportada com precisão. 
- o valor total da UR (amount) no momento do nascimento é o valor líquido, já descontado o MDR (Merchant Discount Rate), que é a taxa de administração cobrada pela adquirente.

#### Dinâmicas de mutação da UR

- uma vez nascida, a UR entra em uma fase de mutação. 
- é fundamental compreender que, embora os atributos de unicidade (a "chave") sejam imutáveis, o conteúdo e a titularidade da UR são dinâmicos. 
- se as partes constituintes — como o valor total ou a titularidade — sofrem alterações, a UR não se transforma em uma nova unidade com nova identidade; ela é atualizada dentro do mesmo registro central.
- como a UR é um "balde" que agrupa transações com os mesmos atributos, seu saldo (amount) pode aumentar ou diminuir diariamente. 
- o registro tem natureza substitutiva: qualquer novo envio de dados para uma UR já existente substitui integralmente o registro anterior
- Atualização por Eventos de Venda e Ajuste:
   - Ajustes Incrementais: se o lojista faz novas vendas ao longo do dia com as mesmas características de uma UR já registrada, a   credenciadora envia uma atualização somando esses novos valores ao saldo total.   
   - Cancelamentos e Chargebacks: Se uma venda é estornada pelo lojista ou contestada pelo portador do cartão (chargeback), a credenciadora deve enviar uma instrução de redução de valor para a registradora. Se o saldo da UR for insuficiente para cobrir o cancelamento, a agenda pode apresentar valores negativos ou gerar débitos em URs futuras, dependendo da configuração da conta do lojista.
   - Deduções Operacionais: Taxas de aluguel de maquininha ou outros débitos contratuais podem ser compensados diretamente no valor das URs, conforme permitido pela Resolução 264, alterando o valor líquido a ser liquidado.
- Alteração de Titularidade: Averbação e Cessão:
  - a mutação mais crítica no contexto do mercado de crédito é a alteração de titularidade. Quando o lojista decide antecipar seus recebíveis com um banco ou um FIDC (Fundo de Investimento em Direitos Creditórios), ocorre a Averbação   
  - a UR permanece com a mesma identificação técnica, mas o campo de "beneficiário" ou "detentor" é alterado. Assim, a credenciadora original é informada de que, na data de liquidação, o depósito não deve ser feito na conta do lojista, mas sim no domicílio bancário da instituição que adquiriu o ativo.
- Constituição de Ônus e Gravames:
  - Diferente da cessão (venda definitiva), a UR pode ser usada como garantia (penhor ou cessão fiduciária) em operações de empréstimo. Isso é conhecido como constituição de gravame. 
  - Bloqueio de Agenda: o banco credor registra um gravame sobre um montante específico de URs. A registradora "trava" essas unidades, impedindo que o lojista as antecipe com outros players ou mude sua titularidade até que a dívida seja quitada.
  - Priorização: O sistema de registro mantém uma hierarquia de prioridade. O primeiro credor a registrar o gravame tem a preferência no recebimento dos recursos em caso de liquidação [url-int].

#### A Morte da UR: Liquidação e Extinção do Ativo

- o ciclo de vida da UR termina com a liquidação financeira. 
- do ponto de vista técnico, a "morte" da UR não é um desaparecimento súbito, mas uma transição de estado de "ativo a receber" para "ativo liquidado".
- o Processo de Liquidação Financeira:
  - a liquidação é o momento do cumprimento das Obrigações de Liquidação (settlement obligations). 
  - a instituição credenciadora deve consultar a agenda de recebíveis na registradora para identificar quem é o titular atual do ativo e qual é o domicílio bancário cadastrado.
  - após o pagamento, a credenciadora deve enviar à registradora um "Informe de Liquidação". Este registro associa o pagamento à respectiva obrigação, podendo ser uma liquidação total ou parcial.
  - uma vez confirmada a liquidação, a UR deixa de compor a agenda de recebíveis futuros e passa a integrar o histórico de ativos performados.
- se ocorrer uma falha no pagamento (por erro de domicílio bancário ou falta de liquidez da credenciadora), deve-se proceder com o fluxo de Rejeição de Liquidação, mantendo a UR "viva" no sistema até que o acerto seja realizado.

#### Exemplos teóricos e suspeitas da prática

Cenário 1: Maquininha com Antecipação Automática
- Na Teoria (Antecipação Pré-Contratada): Segundo a regulamentação, quando há um acordo de antecipação pré-contratado, a UR já deve "nascer" no registro com a data de liquidação acelerada e o valor líquido da taxa de antecipação.   
- Data de Liquidação (dueDate): Em vez de D+30, a data registrada será a data da antecipação (ex: D+1 ou D+2).   
- Valor (amount): O valor da UR já nasce descontando não apenas o MDR, mas também o custo financeiro da antecipação.   
- Campo prePaidAmount: Este campo é preenchido no momento do registro para informar ao sistema que aquele ativo já foi objeto de uma operação financeira imediata.   
- o que provavelmente acontece de fato: neste cenário, a UR tem um ciclo de vida extremamente curto. Ela "nasce" na registradora e, quase simultaneamente, recebe um informe de liquidação. Na prática, a credenciadora está "comprando" o recebível do lojista no momento da captura. 
- o maior desafio aqui é quando existe um gravame de terceiro (ex: um banco onde o lojista tem dívida) sobre essa agenda. 
- se houver um gravame registrado, a credenciadora não pode realizar a antecipação automática, pois o direito sobre aquele valor pertence ao credor prioritário na registradora.

Cenário 2: Multi-Adquirencia e Antecipação Cruzada (Cielo vs. Stone)

- Na Teoria (Interoperabilidade): Esta é a "pedra angular" da reforma do BCB. O lojista pode, sim, antecipar recebíveis de uma adquirente com outra. Para isso:   
  - Opt-in: O lojista deve autorizar a Cielo a consultar sua agenda na Stone. Essa autorização é registrada sistemicamente e transmitida entre as registradoras através do ambiente de interoperabilidade.   
  - Consulta e Oferta: A Cielo consulta as registradoras para ver quais URs a Stone registrou para aquele CNPJ. Com base nisso, faz uma oferta de crédito.   
  Formalização: Ao aceitar, a Cielo registra um contrato de cessão ou gravame na registradora. A titularidade daquelas URs (que continuam sendo identificadas como "origem: Stone") passa para a Cielo.   
  - Liquidação: Na data de vencimento, a Stone é obrigada a depositar o dinheiro na conta indicada pela Cielo.   
- O que acontece com as URs: 
  - As URs não mudam de ID. Elas permanecem com o atributo "Instituição Credenciadora: Stone", pois foi lá que nasceram. 
  - O que muda é a titularidade. A UR agora pertence à Cielo, mas sua "certidão de nascimento" continua apontando para a Stone como a pagadora final.   
O que provavelmente acontece de fato: 
  - Embora a teoria seja fluida, a prática é marcada pela "Guerra das Maquininhas".
  - Resistência Comercial: Adquirentes podem dificultar o envio de informações ou demorar para atualizar agendas, tentando convencer o lojista a antecipar internamente ("oferta de retenção").   
  - Complexidade de Taxas: O lojista muitas vezes não consegue comparar as taxas de forma clara entre diferentes plataformas, pois o cálculo do custo efetivo da antecipação cruzada pode incluir tarifas de TED/DOC ou taxas de serviço das registradoras.
  - Fricção Tecnológica: Problemas de comunicação entre a registradora da Stone (ex: TAG) e a da Cielo (ex: B3) podem causar atrasos na visualização da agenda, impedindo a operação em tempo real.   

#### Desafios Técnicos e Patologias do Sistema de Registro


- A implementação de um sistema que gerencia trilhões de reais em tempo real não ocorre sem falhas operacionais significativas.
- Falhas de Interoperabilidade e Duplicidade
  - a interoperabilidade exige que diferentes registradoras (CERC, TAG, B3, Nuclea) "conversem" perfeitamente. 
  - se uma adquirente registra a UR na TAG e um banco consulta a agenda na B3, a informação deve ser idêntica e instantânea. 
  - historicamente, houve episódios onde a falta de sincronia permitiu que o mesmo recebível fosse utilizado em duas operações diferentes por um curto período, ou que agendas ficassem "invisíveis" para novos credores, prejudicando o acesso do lojista ao crédito.
- Atrasos na Baixa de Gravames e o Impacto no Crédito
- Conflitos entre Agenda da Adquirente e Registro Central:
  - o que o lojista vê no extrato da sua maquininha não bate com o que o banco credor vê na registradora.
  - Diferença de Saldo: Cancelamentos feitos na maquininha podem demorar para serem espelhados na registradora. Se o banco empresta dinheiro com base no saldo "sujo" da registradora, ele corre o risco de não receber o valor total na liquidação.
  - Solução de Divergências: A resolução desses conflitos exige auditorias internas e conciliações diárias, comparando transação por transação, o que aumenta o custo operacional tanto para o varejista quanto para as instituições financeiras.

#### O Valor Econômico da UR e a Matemática Financeira do Registro

- Para o mercado financeiro, a UR é precificada como um título de renda fixa de curto prazo (zero-coupon). O valor da UR no tempo é uma função do valor de face, do risco do arranjo e da taxa de desconto aplicada.
- Na antecipação, aplica-se uma taxa de desconto adicional ($d$) sobre o tempo que falta para a liquidação original
- Se uma UR possui um histórico de muitos chargebacks, ela será precificada com um desconto maior (taxa de juros mais alta).

---

## Referências canônicas

| Assunto | Arquivo |
|---|---|
| Semântica tabular e guardrails | `docs/reference/TAG_RECEIVABLES_AGENDAS.md` |
| Payfac vs TAG (curado Notion) | `eda/tag_payfac_pos/notion/pages/2026-01-29__notion_fetch__payfac_vs_tag.md` |
| Miopia estrutural (registradoras) | `eda/tag_payfac_pos/REGISTRADORAS_DETAILS.md` |
| Queries promovidas | `queries/audit/tag_payfac_pos/` |
| **View enriquecida (DLT)** | `queries/views/create_view_dlt_tag_receivables_enriched_v1.sql` |

### View enriquecida: `DLT_TAG_RECEIVABLES_ENRICHED_V1`

**Localização:** `CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1`

| Métrica | Valor |
|---|---:|
| Linhas totais | 396.168 |
| Unique IDs distintos | 123.585 |
| Clínicas distintas | 1.427 |
| Loads incluídos | 6 (nov/2025 → jan/2026) |

**Características:**
- Grão: `unique_id × obligation` (obrigação expandida)
- Filtro: apenas loads confiáveis (nov/2025+, Jaccard estável)
- Campos de header e obrigação preservados
- `debtor_name` enriquecido (com fallback para Capim)
- `is_latest_load` para filtrar snapshot atual

### Postura "safe"

`CAPIM_DATA.RESTRICTED.TAG_RECEIVABLES_AGENDAS` é útil para análise rápida, mas pode carregar **simplificações/bugs de ETL**. Hipóteses "finas" sobre datas devem ser **validadas empiricamente no DLT** ou via view enriquecida.

---

# TEMA 1: Modelo Conceitual da TAG

## 1.1 Hierarquia de entidades

A TAG organiza recebíveis em três níveis:

```
Ativo/Posição (header)
  └── Obrigações (settlementObligations[])
        └── Liquidações (settlements[])
```

### Nível Header (Ativo/Posição = UR)

| Campo | Descrição |
|---|---|
| `unique_id` | Chave única interna de controle (estável) |
| `key` | Chave única de identificação do ativo (instável — "drifta") |
| `expected_settlement_date` | Data prevista de liquidação **do ativo** |
| `payment_scheme` | Arranjo de pagamento (MCC, VCC, etc.) |
| `debtor` | CNPJ do devedor (credenciadora/adquirente) |
| `balance_amount` | Saldo a liquidar |
| `committed_amount` | Valor comprometido |
| `uncommitted_amount` | Valor livre |
| `settled_amount` | Valor já liquidado |

### Nível Obrigação

| Campo | Descrição |
|---|---|
| `due_date` | **Vencimento original** da obrigação (estável) |
| `expected_settlement_date` | Data prevista de liquidação **da obrigação** (dinâmica) |
| `obligation_type` | `Free` (livre) ou `Committed` (comprometida) |

### Nível Liquidação

| Campo | Descrição |
|---|---|
| `settlement_date` | Data **efetiva** da liquidação |
| `is_rejected` | Se a liquidação foi rejeitada |
| `amount` | Valor liquidado |

## 1.2 Os três conceitos de tempo

| Conceito | Campo | Nível | Comportamento |
|---|---|---|---|
| **Vencimento (original)** | `due_date` | Obrigação | Estável |
| **Previsto** | `expected_settlement_date` | Header e Obrigação | Dinâmico na obrigação |
| **Efetivo** | `settlement_date` | Liquidação | Só existe após liquidar |

### Evidência empírica (DLT)

- `expected_settlement_date` do **header**: estável na janela (~0% de mudança)
- `expected_settlement_date` da **obrigação**: dinâmico (1,87% ≠ due_date geral; 3,23% em `Free`)
- Antecipação (`settlement_date < due_date`): 5,85% em `Free`, 0,01% em `Committed`

**Leitura:** A "data que anda" é o expected da obrigação + data efetiva de liquidação. O tabular pode "jogar a dinâmica" para o lugar errado.

## 1.3 Tipos de obrigação: `Free` vs `Committed`

| Tipo | Significado | `uncommitted_amount > 0` | `committed_amount > 0` |
|---|---|---:|---:|
| **Free** | Parte livre (não onerada) | 14,96% | 0,00% |
| **Committed** | Parte comprometida (onerada) | 0,47% | 2,73% |

- **`Committed`**: valor já reservado a algum credor/efeito (cessão, garantia, etc.)
- **`Free`**: valor disponível para novas operações

---

# TEMA 2: Identidade e Grão

## 2.1 Grão por load

Por `_DLT_LOAD_ID`, o dataset se comporta como **1 linha por UR** (posição), com proxy:

```
clinic_id | payment_scheme | debtor | expected_settlement_date
```

## 2.2 `unique_id` vs `key`

| Direção | Multi-mapping | Interpretação |
|---|---:|---|
| `unique_id → key` | ~0% | Um unique_id aponta para um único key |
| `key → unique_id` | ~20% | Um key aparece com múltiplos unique_ids |

**Conclusão:** `unique_id` é o melhor candidato para **identidade estável** ao costurar snapshots. `key` "drifta" e precisa de explicação operacional.

## 2.3 Estabilidade do `unique_id`

Para `unique_id` com lacunas na janela ("some e volta"):

| Atributo | % com mudança |
|---|---:|
| `key` | 0,00% |
| `debtor` | 0,00% |
| `payment_scheme` | 0,00% |
| amounts (balance/settled/etc.) | 0,49% |

**Leitura:** Dentro do mesmo `unique_id`, o retorno não vem "com identidade diferente". A intermitência é fenômeno de presença/ausência, não drift.

## 2.4 Fingerprints estruturais

Testamos múltiplas versões de fingerprint para identificar "a mesma obrigação" através de URs:

| Versão | Composição | Multi-unique_id |
|---|---|---:|
| v1 | clinic_id \| scheme \| debtor \| due_date \| type | 19,99% |
| v2 | v1 + expected_settlement_date | (similar) |
| v3 | v2 + valores monetários | 18,50% |
| v4 | v1 (sem valores) | 19,99% |

**Conclusão:** Incluir valores monetários não reduz significativamente o multi-mapping. O fenômeno é estrutural.

---

# TEMA 3: Dinâmica Temporal e Rearranjo

## 3.1 O "sumiço" de unique_ids

Na janela (12 loads):

| Métrica | Valor |
|---|---:|
| unique_ids na janela | 625.006 |
| unique_ids no latest | 96.534 |
| **missing no latest** | **84,55%** |

### Buckets do missing (último estado conhecido)

| Bucket | % do missing |
|---|---:|
| balance=0 & settled=0 | 55,47% |
| balance=0 & settled>0 | 24,30% |
| **balance>0** (crítico) | **20,23%** |

### Horizonte do missing (`expected_settlement_date`)

| Horizonte | % |
|---|---:|
| Passado (<0d) | 87,19% |
| 0-7 dias | 0,86% |
| 8-30 dias | 2,26% |
| 31-90 dias | 4,22% |
| 91+ dias (futuro) | 5,47% |

**Leitura:** A maioria do missing é de URs com expected no passado, mas existe cauda no futuro — "retenção de zerados" não basta como explicação.

## 3.2 Padrão de substituição (fingerprint v4)

| Métrica | Valor |
|---|---:|
| Fingerprints totais | 485.113 |
| Multi-unique_id | 19,99% |
| **Padrão de substituição** | **1,55%** |

Para os 7.539 fingerprints com substituição:

| Métrica | Valor |
|---|---:|
| Com múltiplos expected_dates | 0,62% |
| Média de datas distintas | 1,01 |

**Leitura:**
- Multi-mapping (~20%) confirma "rearranjo" — mesma obrigação aparece sob diferentes URs
- Substituição limpa ("um morre, outro nasce") é rara (~1,5%)
- Mudança de expected_date quase inexistente (<1%) — **refuta** hipótese de reconstrução por mudança de data

## 3.3 Jaccard entre loads consecutivos (Payfac)

| Transição | Clínicas | Unique IDs | Observação |
|---|---:|---:|---|
| 1→2 (02/out) | 0,20% | 0,05% | Disjunto |
| 4→5 (20-21/out) | **0,00%** | **0,00%** | Mudança de escopo total |
| 7→8 (nov) | **90,35%** | 72,25% | Estável |
| 10→11 (dez-jan) | **91,54%** | 78,12% | Estável |
| 11→12 (jan/26) | 82,89% | 73,46% | |

**Leitura:**
- Outubro/2025: descontinuidades abruptas (mudança de escopo no pipeline)
- Novembro+: estabilizado em 70-90% para clínicas, 60-78% para unique_ids
- Variação residual de unique_ids compatível com nascimento/morte natural de URs

---

# TEMA 4: Cobertura e Miopia

## 4.1 Debtors no recorte Payfac (latest)

| CNPJ | Nome | % unique_ids |
|---|---|---:|
| 40634135000123 | CAPIM TECNOLOGIA E SERVICOS LTDA | 26,83% |
| 16501555000157 | STONE PAGAMENTOS S.A. | 23,43% |
| 18727053000174 | PAGAR.ME PAGAMENTOS S.A. | 22,91% |
| 08561701000101 | PAGSEGURO INTERNET S/A | 13,77% |
| (outros 41) | Cauda longa | <14% |

**Leitura:** Top 4 debtors concentram ~87% das unique_ids. Cauda longa de dezenas com <1%.

## 4.2 Hipótese de miopia por credenciadora

Nem toda credenciadora registra na TAG (ou registra completamente). Evidências:

- Concentração em poucos debtors (Capim, Stone, Pagar.me, PagSeguro)
- Clínicas com Payfac ativo mas sem dados TAG correspondentes
- Bucket `balance>0` missing dominado por combinações específicas de debtor × scheme

## 4.3 Miopia temporal (opt-in) e assimetria por debtor (novo)

Além da miopia estrutural (TAG ≠ mercado inteiro), existe um componente **temporal** de observabilidade:

- Ao alinhar clínicas por **mês do 1º opt-in** (âncora canônica no DLT: `DLT_DATA.TAG.OPTIN_REQUESTS`, `MIN(optin_response:createdAt)` por clínica),
  a composição de liquidações (`settlement`) antes/depois do opt-in é **assimétrica**:
  - **Stone/PagarMe** exibem liquidações pré‑opt‑in com muito mais frequência
  - **Outros** aparecem majoritariamente **pós‑opt‑in**

Leitura operacional:
- “Não vi antes de M” pode ser **censura por opt‑in** (observabilidade), e não ausência do fenômeno.
- Para comparabilidade de mix/cobertura, prefira janelas **pós‑opt‑in** (ex.: \(M0..M+2\)).

Query reexecutável (diagnóstico):
- `queries/audit/tag_payfac_pos/diagnostics__tag_optin_temporal_myopia_cohort_offset_v1.sql`

---

# TEMA 5: Qualidade do Pipeline

## 5.1 Infraestrutura DLT

Tabelas em `DLT_DATA.TAG`:

| Tabela | Descrição |
|---|---|
| `RECEIVABLES_AGENDA` | Header/posição do ativo |
| `RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS` | Obrigações |
| `RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS__SETTLEMENTS` | Liquidações |
| `FAILED_AGEND_REQUESTS` | Falhas de consulta |
| `_DLT_LOADS` | Metadados de loads |

## 5.2 Falha operacional vs missing

| Métrica | Valor |
|---|---:|
| Correlação missing × falha (latest) | 0,07% |
| Correlação missing × falha (qualquer load) | 0,00% |

**Conclusão:** Falha operacional **não explica** o fenômeno macro do missing.

## 5.3 Estabilidade do pipeline por período

| Período | Clínicas missing (Payfac) | Jaccard clínicas |
|---|---:|---:|
| Outubro/2025 (loads 1-6) | 50-86% | 0-76% |
| Novembro+ (loads 7-12) | **0%** | 70-91% |

### Cobertura Payfac por load

| Período | % Payfac do total de clínicas |
|---|---:|
| Out/2025 (loads antigos) | 13-19% |
| Nov/2025+ | **100%** |
| Jan/2026 (latest) | 98,88% |

**Conclusão:** Pipeline estabilizou a partir de novembro/2025. Loads anteriores tinham escopo inconsistente.

## 5.4 Buckets "missing" e "some e volta" por load

| Load | Data | Clínicas | Clín. missing | Clín. some-volta | UIDs | UIDs missing | UIDs some-volta |
|---:|---|---:|---:|---:|---:|---:|---:|
| 1-6 | out/25 | 2-4.808 | 50-86% | 33-100% | 39-349k | 67-98% | 11-89% |
| 7 | 06/nov | 637 | **0%** | 95% | 43.009 | 26% | 78% |
| 12 | 27/jan | 1.427 | **0%** | 58% | 96.534 | 0% | 36% |

**Leitura:** "Some e volta" diminui gradualmente conforme o load "amadurece" (100% → 36% para UIDs).

---

# TEMA 6: Conclusões e Próximos Passos

## Conclusões consolidadas

### ✅ Confirmado empiricamente

1. **`unique_id` é estável** — não há drift de atributos (`key`, `debtor`, `scheme`) dentro do mesmo `unique_id`

2. **O "sumiço" é majoritariamente técnico:**
   - Mudança de escopo do pipeline (outubro → novembro)
   - Nascimento/morte natural de URs por data
   - **Não** é falha operacional

3. **Rearranjo existe, mas é limitado:**
   - ~20% dos fingerprints aparecem em múltiplos unique_ids
   - Apenas ~1,5% com substituição limpa
   - Quase nunca acompanhado de mudança de expected_date

4. **Pipeline estável desde novembro/2025:**
   - Missing de clínicas Payfac = 0%
   - Jaccard entre loads: 70-91%

5. **Miopia por debtor/credenciadora persiste:**
   - Top 4 debtors = 87% do volume
   - Cauda longa pouco representada

6. **Miopia temporal assimétrica (opt-in) existe:**
   - Ao alinhar por `first_optin_at` (DLT), Stone/PagarMe exibem histórico pré‑opt‑in de forma desproporcional vs “Outros”.
   - Implicação: parte do “gap” e do “mix” pode ser efeito de **censura temporal** (observabilidade), não apenas cobertura estrutural.

### ❓ Hipóteses abertas

| ID | Hipótese | Status |
|---|---|---|
| H1 | Escopo/horizonte: latest é "posição consultada", não universo total | Parcialmente confirmada |
| H2 | Cobertura parcial por debtor/scheme | Confirmada |
| H3 | Falha operacional explica missing | **Refutada** |
| H4 | Rearranjo por mudança de expected_date | **Refutada** |
| H5 | Causalidade do multi-mapping (pipeline vs TAG) | Aberta |
| H6 | Impacto do "some e volta" para conciliação | Aberta |
| H7 | Mecanismo exato da assimetria pré‑opt‑in (Stone/PagarMe vs outros) | Aberta |

## Próximos passos sugeridos

1. **Definir janela "confiável"** — usar apenas loads de novembro/2025 em diante para análises que dependam de estabilidade

2. **Investigar causalidade do rearranjo** — cruzar com logs de API para entender se multi-mapping é artefato técnico ou reorganização real

3. **Documentar debtor dictionary** — mapear CNPJs não identificados e atualizar `SOURCE_RECEIVABLE_DEBTORS`

4. **Quantificar impacto para conciliação** — dado que ~36% dos unique_ids exibem "some e volta", medir impacto em análises de cohort/retenção

5. **Padronizar coortes por opt-in (DLT)** — usar `OPTIN_REQUESTS` como âncora de observabilidade e reportar métricas em \(M0..M+2\) quando o objetivo for comparabilidade pós‑opt‑in.

---

## Apêndice: Queries promovidas

As queries de EDA estabilizadas foram promovidas para `queries/audit/tag_payfac_pos/`:

| Arquivo | Categoria | Descrição |
|---|---|---|
| `healthcheck__dlt_pipeline_v1.sql` | healthcheck | Catálogo e healthcheck do pipeline |
| `grain__agenda_unique_id_v1.sql` | grain | Grão do RECEIVABLES_AGENDA |
| `grain__key_vs_unique_id_temporal_v1.sql` | grain | KEY vs UNIQUE_ID temporal |
| `semantics__temporal_axes_v1.sql` | semantics | Eixos temporais (due/expected/settlement) |
| `semantics__obligation_type_v1.sql` | semantics | Free vs Committed |
| `diagnostics__load_jaccard_payfac_v1.sql` | diagnostics | Jaccard entre loads (Payfac) |
| `diagnostics__buckets_missing_by_load_v1.sql` | diagnostics | Buckets missing/some-e-volta |
| `diagnostics__payfac_coverage_by_load_v1.sql` | diagnostics | Cobertura Payfac por load |
| `diagnostics__tag_optin_temporal_myopia_cohort_offset_v1.sql` | diagnostics | Coortes pelo 1º opt‑in e composição de liquidações em \(M\pm X\) (Capim vs Stone/PagarMe vs Outros) |
| `reference__debtor_mapping_v1.sql` | reference | Mapeamento de debtors |
| `reference__debtor_concentration_payfac_v1.sql` | reference | Concentração de debtors (Payfac) |
| `fingerprint__obligation_structural_v1.sql` | fingerprint | Fingerprint estrutural de obrigações |

### Convenção de nomenclatura

```
<categoria>__<descrição>_v<versão>.sql
```

Para detalhes, ver `queries/audit/tag_payfac_pos/README.md`.
