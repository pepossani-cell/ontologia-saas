
import sys
import os
from pathlib import Path
import pandas as pd
import re
from collections import Counter

# Adiciona o diretório PAI ao sys.path para importar o utilitário
sys.path.append(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from _utils.sf_connection_refactor import run_query

def analyze_templates():
    print("=== INICIANDO ANÁLISE PROFUNDA DE DOCUMENT TEMPLATES ===")
    
    # 1. Extração de Títulos e Nomes (Volume Total)
    print("\n1. Baixando metadados de templates (NAME e TITLE)...")
    query_meta = """
    SELECT ID, NAME, TITLE
    FROM CAPIM_DATA.DASH_PRODUCTION.DOCUMENT_TEMPLATES
    WHERE DISCARDED_AT IS NULL
    """
    df_meta = run_query(query_meta)
    
    if df_meta is None or df_meta.empty:
        print("Nenhum template encontrado.")
        return

    # Normalização de texto para análise
    def normalize_text(text):
        if not isinstance(text, str): return ""
        text = text.lower()
        text = re.sub(r'[^\w\s]', '', text) # remove pontuação
        return text

    # Análise de Frequência de Termos em Títulos
    print("\n--- Top Termos em Títulos ---")
    titles = [normalize_text(t) for t in df_meta['TITLE'].dropna()]
    title_words = []
    for t in titles:
        title_words.extend([w for w in t.split() if len(w) > 3]) # Ignora palavras curtas
    
    print(pd.Series(title_words).value_counts().head(20))

    # Categorização Heurística
    print("\n--- Categorização Semântica (Estimativa) ---")
    categories = {
        'ATESTADO': ['atestado', 'comparecimento', 'medico', 'afastamento'],
        'RECEITUARIO': ['receita', 'receituario', 'medicamento', 'prescricao'],
        'CONTRATO': ['contrato', 'prestacao', 'servico', 'termo', 'adesao'],
        'POS_OPERATORIO': ['pos', 'operatorio', 'recomendacoes', 'cuidados', 'cirurgia'],
        'ENCAMINHAMENTO': ['encaminhamento', 'solicitacao', 'exame'],
        'ORCAMENTO': ['orcamento', 'plano', 'tratamento'],
        'ANAMNESE': ['anamnese', 'ficha', 'clinica'],
        'DECLARACAO': ['declaracao']
    }
    
    def categorize(text):
        text = normalize_text(text)
        for cat, keywords in categories.items():
            if any(k in text for k in keywords):
                return cat
        return 'OUTROS'

    df_meta['CATEGORY'] = df_meta['TITLE'].apply(categorize)
    print(df_meta['CATEGORY'].value_counts(normalize=True))

    # 2. Análise de Conteúdo (Amostragem)
    print("\n2. Baixando amostra de CONTEÚDO (100 templates variados)...")
    # Pega uma amostra estratificada por categoria (se possível via SQL seria melhor, mas aqui faremos simples)
    # Vamos pegar IDs aleatórios para não enviesar
    query_content = """
    SELECT ID, CONTENT
    FROM CAPIM_DATA.DASH_PRODUCTION.DOCUMENT_TEMPLATES
    WHERE DISCARDED_AT IS NULL
    ORDER BY RANDOM()
    LIMIT 200
    """
    df_content = run_query(query_content)
    
    # Análise de Placeholders {{ariavel}} ou VARIAVEL
    print("\n--- Análise de Placeholders (Variáveis Dinâmicas) ---")
    placeholders = []
    # Regex para capturar padrões comuns de template: {{...}}, %...%, ou palavras em MAIÚSCULO soltas
    regex_curly = r'\{\{([^}]+)\}\}'
    regex_percent = r'%([^%]+)%'
    
    for content in df_content['CONTENT'].dropna():
        # Decodificar HTML entities básico se necessário (mas o regex pega igual)
        found_curly = re.findall(regex_curly, content)
        found_percent = re.findall(regex_percent, content)
        placeholders.extend(found_curly)
        placeholders.extend(found_percent)
        
    print("Top 15 Variáveis Identificadas:")
    print(pd.Series(placeholders).value_counts().head(15))

    # Análise de Tamanho/Complexidade
    df_content['LEN'] = df_content['CONTENT'].str.len()
    print("\n--- Estatísticas de Tamanho do Conteúdo (Caracteres) ---")
    print(df_content['LEN'].describe())

if __name__ == "__main__":
    analyze_templates()
