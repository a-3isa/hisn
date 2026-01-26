import sqlite3

DB_PATH = r'd:\\hisn\\assets\\content\\Quraan.sqlite'

def verify():
    conn = sqlite3.connect(DB_PATH)
    cursor = conn.cursor()
    
    print("--- Schema Check ---")
    cursor.execute('PRAGMA table_info("ALL")')
    for col in cursor.fetchall():
        if col[1] == 'chunks':
            print(f"Column 'chunks': Type={col[2]}")

    print("\n--- Data Sample Check ---")
    cursor.execute('SELECT chunks, count(*) as ayah_count, sum(length(AYA)) as approx_chars FROM "ALL" GROUP BY chunks LIMIT 5')
    summary = cursor.fetchall()
    for row in summary:
        print(f"Chunk {row[0]}: {row[1]} ayahs")

    print("\n--- Detailed First Chunk Check ---")
    cursor.execute('SELECT chunks, AYA FROM "ALL" ORDER BY SURA_num, AYA_num LIMIT 10')
    rows = cursor.fetchall()
    
    current_chunk = None
    chunk_words = 0
    for chunk_id, text in rows:
        if chunk_id != current_chunk:
            if current_chunk is not None:
                print(f"Chunk {current_chunk} Total Words: {chunk_words}")
            current_chunk = chunk_id
            chunk_words = 0
        words = len(text.split())
        chunk_words += words
        print(f"  Ayah (Words: {words}) -> Chunk {chunk_id}")
    
    print(f"Chunk {current_chunk} Total Words: {chunk_words}")
    
    conn.close()

if __name__ == "__main__":
    verify()
