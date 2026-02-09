# Como anexar imagens no Notion (upload privado)

## Por que não dá via Notion MCP (hoje)
O **Notion MCP hospedado (OAuth)** ainda **não suporta upload de arquivos/imagens**.  
Fonte (FAQ “Does Notion MCP support file uploads?”): `https://developers.notion.com/guides/mcp/get-started-with-mcp`

Se você precisa de **upload privado** (arquivo hospedado no Notion, não via URL pública), use a **Notion File Upload API** (Bearer token) e anexe a imagem como bloco.

## Pré‑requisitos
1) Criar uma **integração interna** no Notion e copiar o **secret token** (Bearer).
2) Na página alvo, abrir **Connections** e conectar a integração (dar permissão).

## Script pronto no repo (recomendado)
Script:
- `eda/tag_payfac_pos/notion/upload_private_image_to_page.py`

O script:
- faz o upload (single-part) via File Upload API;
- aguarda `status='uploaded'`;
- anexa como bloco `image` via `PATCH /blocks/{page_id}/children`.

### Variável de ambiente
Por padrão, o script lê o token da env var:
- `NOTION_API_KEY`

> Dica: o script também carrega `.env` automaticamente (se existir) para facilitar o uso local.

### Exemplo (anexar um plot desta investigação)

```bash
setx NOTION_API_KEY "secret_xxx"
python eda/tag_payfac_pos/notion/upload_private_image_to_page.py ^
  --page-id 2f55555a-1e3f-81ed-a885-cbc0e0a0bb95 ^
  --image eda/tag_payfac_pos/plots/timeseries__payfac_vs_tag__active_clinics_gap__v1.png ^
  --caption "Série mensal: Payfac × TAG — gap de clínicas (active)."
```

### Controlar onde a imagem entra na página (position)
Por default o Notion **anexa no fim**. O script suporta inserir:
- no **topo**: `--position start`
- no **fim**: `--position end` (default)
- **após um bloco específico**: `--position after_block --after-block-id <UUID>`

Para pegar o `after-block-id`: no Notion, clique no bloco (ex.: um heading) → **Copy link to block** → extraia o UUID do link.

#### Inserção “automática” (inferir posição por texto)
Para não depender de copiar IDs, você pode inserir após o **primeiro bloco cujo texto contenha um trecho**:
- `--position after_block --after-block-text "Interpretação temporal"`

E, se a âncora não existir ainda (página em composição), criar o heading e inserir logo depois:
- `--position after_block --after-block-text "Interpretação temporal" --ensure-heading "h2:Interpretação temporal"`

## Export Notion -> Markdown (atualização contrária)
Se você editar o conteúdo diretamente no Notion e quiser **atualizar o markdown no repo**, use:
- Script: `eda/tag_payfac_pos/notion/sync_page_to_markdown.py`

Suporta apenas (robusto para EDA):
- texto (`paragraph`), headings (`heading_1/2/3`), listas (`bulleted_list_item`) e `divider`
- reconstrói `**bold**` e `` `code` `` via `annotations`

Exemplo (sobrescrever o arquivo fonte no repo):

```bash
python eda/tag_payfac_pos/notion/sync_page_to_markdown.py ^
  --page-id 2f55555a-1e3f-81ed-a885-cbc0e0a0bb95 ^
  --out eda/tag_payfac_pos/notion/pages/2026-01-27__tag_payfac_pos__miopia_tag__sintese.md ^
  --print-stats
```

> Observação (Windows): o `stdout` pode mostrar acentos “quebrados” dependendo da codificação do terminal; o arquivo gravado via `--out` é UTF‑8.

## Como funciona (internamente)
1) `POST /v1/file_uploads` (mode=`single_part`) → retorna `file_upload_id`
2) `POST /v1/file_uploads/{id}/send` (multipart/form-data) → envia bytes
3) `GET /v1/file_uploads/{id}` até `status='uploaded'`
4) `PATCH /v1/blocks/{page_id}/children` → adiciona bloco `image` com `type='file_upload'`

Referências oficiais:
- `https://developers.notion.com/docs/working-with-files-and-media`
- `https://developers.notion.com/reference/create-a-file-upload`
- `https://developers.notion.com/reference/send-a-file-upload`
- `https://developers.notion.com/reference/patch-block-children`
- `https://developers.notion.com/reference/file-object` (type=`file_upload`)

