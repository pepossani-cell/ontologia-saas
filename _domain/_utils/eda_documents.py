
import sys
import os
import pandas as pd
import re

# Adiciona o diretório PAI ao sys.path para importar o utilitário
sys.path.append(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from _utils.sf_connection_refactor import run_query

def analyze_documents():
    print("=== INICIANDO ANÁLISE PROFUNDA DE DOCUMENTOS (UPLOADS) ===")
    
    # Focar apenas em UploadFile para entender o que é "externo"
    query = """
    SELECT NAME
    FROM CAPIM_DATA.DASH_PRODUCTION.DOCUMENTS
    WHERE DISCARDED_AT IS NULL
      AND DOCUMENTABLE_TYPE = 'UploadFile'
    LIMIT 20000
    """
    df = run_query(query)
    
    if df is None or df.empty:
        print("Nenhum documento encontrado.")
        return

    def normalize_text(text):
        if not isinstance(text, str): return ""
        text = text.lower()
        # Manter numeros pode ser interessante (ex: "raio-x 2")
        text = re.sub(r'[^\w\s]', ' ', text) 
        return text

    # Extensão de arquivo (inferida do nome)
    df['EXT'] = df['NAME'].apply(lambda x: x.split('.')[-1].lower() if '.' in str(x) else 'sem_ext')
    print("\n--- Top Extensões ---")
    print(df['EXT'].value_counts().head(10))

    # Termos mais comuns nos nomes (ignorando extensões comuns)
    ignore_words = ['pdf', 'jpg', 'jpeg', 'png', 'docx', 'sem_ext', 'whatsapp', 'image', 'arquivo', 'documento']
    
    names = [normalize_text(n) for n in df['NAME'].dropna()]
    all_words = []
    for n in names:
        words = [w for w in n.split() if w not in ignore_words and len(w) > 3]
        all_words.extend(words)
        
    print("\n--- Top Termos em Nomes de Arquivo ---")
    print(pd.Series(all_words).value_counts().head(30))

    # Padrões Específicos (Regex)
    patterns = {
        'EXAME': r'(exame|sangue|laborat|analise)',
        'IMAGEM': r'(raio|rx|panor|periap|tomog|foto)',
        'FOTO_WHATSAPP': r'(whatsapp|image-20)', # Padrão comum de exportação WA
        'DOCUMENTO_PESSOAL': r'(cpf|rg|cnh|identi)',
        'ANAMNESE_DIGIT': r'(anamne|ficha)',
        'CONTRATO_ASSINADO': r'(contrato|assinado|scan)'
    }
    
    print("\n--- Categorização por Regex (Amostra 20k) ---")
    for cat, regex in patterns.items():
        count = df['NAME'].str.count(regex, flags=re.IGNORECASE).sum()
        print(f"{cat}: {count} ocorrências")

if __name__ == "__main__":
    analyze_documents()
