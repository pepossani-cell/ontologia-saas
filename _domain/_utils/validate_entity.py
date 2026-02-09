"""
validate_entity.py — Validação genérica de docs de entidade vs Snowflake

Uso:
    python validate_entity.py BUDGETS
    python validate_entity.py PATIENTS
    python validate_entity.py --all   # Valida todas as entidades com frontmatter

O script:
1. Lê o frontmatter YAML do arquivo _docs/reference/{ENTITY}_REFACTOR.md
2. Executa queries de validação contra Snowflake
3. Compara claims do doc com dados reais
"""
import sys
import os
import re
import argparse
from pathlib import Path

# Adiciona utils ao path
sys.path.append(str(Path(__file__).parent))
from sf_connection_refactor import run_query

# Paths
DOCS_DIR = Path(__file__).parent.parent / "_docs" / "reference"


def parse_frontmatter(filepath: Path) -> dict:
    """Extrai frontmatter YAML do arquivo markdown."""
    content = filepath.read_text(encoding="utf-8")
    
    # Match frontmatter entre ---
    match = re.match(r"^---\s*\n(.*?)\n---", content, re.DOTALL)
    if not match:
        return {}
    
    frontmatter_text = match.group(1)
    
    # Parse simples (não usa yaml para evitar dependência extra)
    result = {}
    current_key = None
    current_list = None
    
    for line in frontmatter_text.split("\n"):
        # Ignora comentários e linhas vazias
        if line.strip().startswith("#") or not line.strip():
            continue
            
        # Detecta key: value
        if ":" in line and not line.startswith(" ") and not line.startswith("-"):
            parts = line.split(":", 1)
            key = parts[0].strip()
            value = parts[1].strip() if len(parts) > 1 else ""
            
            # Remove comentários inline
            if "#" in value:
                value = value.split("#")[0].strip()
            
            if value:
                # Remove aspas
                value = value.strip('"').strip("'")
                result[key] = value
            else:
                # Pode ser início de lista ou objeto
                current_key = key
                current_list = []
                result[key] = current_list
        elif line.strip().startswith("-") and current_key:
            # Item de lista
            item = line.strip()[1:].strip()
            # Remove comentários inline
            if "#" in item:
                item = item.split("#")[0].strip()
            if current_list is not None:
                current_list.append(item)
    
    return result


def validate_entity(entity_name: str) -> dict:
    """Valida uma entidade contra Snowflake."""
    
    # Encontra o arquivo
    doc_path = DOCS_DIR / f"{entity_name.upper()}_REFACTOR.md"
    if not doc_path.exists():
        print(f"❌ Arquivo não encontrado: {doc_path}")
        return {"status": "NOT_FOUND"}
    
    print(f"\n{'=' * 60}")
    print(f"VALIDANDO: {entity_name.upper()}")
    print(f"{'=' * 60}")
    
    # Parse frontmatter
    fm = parse_frontmatter(doc_path)
    if not fm:
        print("❌ Frontmatter não encontrado ou inválido")
        return {"status": "NO_FRONTMATTER"}
    
    print(f"\n📄 Frontmatter parseado:")
    print(f"   entity: {fm.get('entity', '?')}")
    print(f"   grain: {fm.get('grain', '?')}")
    print(f"   last_verified: {fm.get('last_verified', '?')}")
    
    # Determina tabela (entity name em lowercase)
    table_name = fm.get("entity", entity_name).lower()
    
    results = {}
    
    # 1. Janela temporal e total
    print(f"\n1️⃣ JANELA TEMPORAL E TOTAL")
    print("-" * 40)
    
    q1 = f"""
    SELECT 
        MIN(created_at) AS first_record,
        MAX(created_at) AS last_record,
        COUNT(*) AS total_records
    FROM CAPIM_DATA.DASH_PRODUCTION.{table_name}
    """
    
    df1 = run_query(q1)
    if df1 is not None and not df1.empty:
        print(df1.to_string(index=False))
        results["temporal"] = {
            "first": str(df1.iloc[0]["FIRST_RECORD"]),
            "last": str(df1.iloc[0]["LAST_RECORD"]),
            "total": int(df1.iloc[0]["TOTAL_RECORDS"])
        }
        
        # Compara com doc
        doc_start = fm.get("start", "?")
        doc_total = fm.get("total_records", "?")
        
        # Extrai data do temporal_window se existir no formato nested
        if "temporal_window" in fm:
            # O parse simples não captura nested, então vamos ler direto
            pass
        
        print(f"\n📄 Doc claims: total_records={doc_total}")
    else:
        print("❌ Erro ao executar query")
        results["temporal"] = {"status": "ERROR"}
    
    # 2. Nulls em campos críticos (grain)
    grain = fm.get("grain", "id")
    print(f"\n2️⃣ NULLS NO GRAIN ({grain})")
    print("-" * 40)
    
    q2 = f"""
    SELECT 
        COUNT(*) AS total,
        SUM(CASE WHEN {grain} IS NULL THEN 1 ELSE 0 END) AS null_grain,
        ROUND(100.0 * SUM(CASE WHEN {grain} IS NULL THEN 1 ELSE 0 END) / COUNT(*), 2) AS pct_null_grain
    FROM CAPIM_DATA.DASH_PRODUCTION.{table_name}
    """
    
    df2 = run_query(q2)
    if df2 is not None and not df2.empty:
        print(df2.to_string(index=False))
        results["grain_nulls"] = {
            "total": int(df2.iloc[0]["TOTAL"]),
            "null_count": int(df2.iloc[0]["NULL_GRAIN"]),
            "null_pct": float(df2.iloc[0]["PCT_NULL_GRAIN"])
        }
    else:
        print("❌ Erro ao executar query")
    
    # 3. Amostra de registros recentes
    print(f"\n3️⃣ AMOSTRA RECENTE (5 registros)")
    print("-" * 40)
    
    q3 = f"""
    SELECT *
    FROM CAPIM_DATA.DASH_PRODUCTION.{table_name}
    ORDER BY created_at DESC
    LIMIT 5
    """
    
    df3 = run_query(q3)
    if df3 is not None and not df3.empty:
        # Mostra só algumas colunas para não poluir
        cols_to_show = [c for c in df3.columns if c.upper() in ["ID", "CREATED_AT", "STATUS", "CLINIC_ID", "PATIENT_ID"]][:5]
        if cols_to_show:
            print(df3[cols_to_show].to_string(index=False))
        else:
            print(df3.iloc[:, :5].to_string(index=False))
    
    print(f"\n{'=' * 60}")
    print(f"VALIDAÇÃO CONCLUÍDA: {entity_name.upper()}")
    print(f"{'=' * 60}")
    
    return results


def list_available_entities() -> list:
    """Lista entidades disponíveis para validação."""
    entities = []
    for f in DOCS_DIR.glob("*_REFACTOR.md"):
        entity = f.stem.replace("_REFACTOR", "")
        entities.append(entity)
    return entities


def main():
    parser = argparse.ArgumentParser(description="Valida docs de entidade vs Snowflake")
    parser.add_argument("entity", nargs="?", help="Nome da entidade (ex: BUDGETS)")
    parser.add_argument("--all", action="store_true", help="Valida todas as entidades")
    parser.add_argument("--list", action="store_true", help="Lista entidades disponíveis")
    
    args = parser.parse_args()
    
    if args.list:
        entities = list_available_entities()
        print("Entidades disponíveis:")
        for e in entities:
            print(f"  - {e}")
        return
    
    if args.all:
        entities = list_available_entities()
        if not entities:
            print("Nenhuma entidade encontrada em", DOCS_DIR)
            return
        for entity in entities:
            validate_entity(entity)
    elif args.entity:
        validate_entity(args.entity)
    else:
        parser.print_help()


if __name__ == "__main__":
    main()
