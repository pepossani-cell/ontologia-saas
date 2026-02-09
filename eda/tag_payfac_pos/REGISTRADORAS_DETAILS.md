# Registradoras (IMFs) — por que TAG “não é o mercado inteiro”

Este arquivo existe para evitar um erro recorrente neste estudo: interpretar “não vi na TAG” como “não existe recebível / não existe POS”.

## 1) Contexto (alto nível)
A agenda de recebíveis no Brasil é **descentralizada**: a localização do inventário depende de qual credenciadora/adquirente o estabelecimento comercial usa e em qual infraestrutura ela registra.

Consequência prática:
- Uma consulta exclusiva à TAG pode ser **parcial** para um CNPJ, mesmo que haja transações de cartão acontecendo em outra infraestrutura.

## 2) Principais IMFs/registradoras (mapa mental)
Lista não exaustiva, mas útil para calibrar “miopia”:

- **TAG (Stone)**: ecossistema Stone e parceiros.
- **CERC**: ecossistema com forte presença de outros adquirentes/subadquirentes.
- **Núclea (CIP)**: ecossistema com outros adquirentes/subadquirentes.
- **B3**: ecossistema com novos entrantes e diversificação de ativos.

> Regra prática: “ausente na TAG” não elimina a hipótese de recebíveis em CERC/Núclea/B3.

## 3) Armadilhas comuns (miopia)
- **Opt‑in/anuência parcial**: a autorização pode ser granular (e variar por adquirente/infra).
- **Latência/interoperabilidade**: mudanças em uma IMF podem demorar a refletir em outra.
- **Campos “locais”**: métricas de “saldo livre” em uma infraestrutura não garantem liquidez real se houver gravames em outra.

### Armadilha adicional (nova): miopia temporal assimétrica (mesmo dentro da TAG)
Mesmo quando a clínica está “dentro da TAG”, a observabilidade pode ser **censurada no tempo** por opt-in (início do acesso/consulta).

Evidência operacional desta EDA:
- Ao alinhar por **mês do 1º opt‑in** (DLT `OPTIN_REQUESTS`) e olhar liquidações (`settlement`) antes/depois,
  Stone/PagarMe exibem “histórico pré‑opt‑in” com muito mais frequência do que “Outros”.

Regra prática:
- “Ausente antes de M” pode significar **não observável** (temporal) e não “não existe”.
- Para comparabilidade, prefira janelas **pós‑opt‑in** (ex.: \(M0..M+2\)) quando analisar mix/cobertura.

## 4) Como isso entra na árvore de decisão deste estudo
Quando uma clínica está **Payfac‑ativa no mês**, mas:
- **TAG está ausente (ever=0)**, ou
- **TAG só aparece “fora do mês”** (por settlement/due),

a leitura correta tende a ser:
- **“inconclusivo por miopia”**, a menos que existam sinais SaaS/POS que sustentem “provável divide balcão”.

Referências internas úteis:
- Semântica TAG (status/datas/“grid amount=0”): `docs/reference/TAG_RECEIVABLES_AGENDAS.md`
- Classe “inconclusivo por miopia” vs “provável divide balcão”: `eda/tag_payfac_pos/DECISION_TREE.md`