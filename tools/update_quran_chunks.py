import sqlite3
import re

DB_PATH = r'd:\\hisn\\assets\\content\\Quraan.sqlite'

def count_words(text):
    if not text:
        return 0
    # Simple whitespace split, could be refined for Arabic specific punctuation if needed
    # but usually space is sufficient for word count approximation in this context.
    return len(text.split())

def update_chunks():
    print(f"Connecting to database at {DB_PATH}...")
    try:
        conn = sqlite3.connect(DB_PATH)
        cursor = conn.cursor()

        # Check existing schema for 'chunks' column
        cursor.execute("PRAGMA table_info(\"ALL\")")
        columns = cursor.fetchall()
        col_names = [c[1] for c in columns]
        
        if 'chunks' in col_names:
            print("Dropping existing 'chunks' column...")
            # SQLite drop column support depends on version, but try standard way
            try:
                cursor.execute("ALTER TABLE \"ALL\" DROP COLUMN chunks")
            except sqlite3.OperationalError:
                print("Could not drop column directly (older SQLite?), recreating table might be needed or just ignoring if we can overwrite.")
                # If we assume we can just overwrite, it might be fine, but we want to change type to INTEGER.
                # If DROP fails, it's safer to proceed, but type might remain TEXT unless we do full migrate.
                # Let's try to continue, assuming we can just add it if missing, or ignore if present (but we want to clear it).
                pass

        if 'chunks' not in col_names or True: # Try adding if dropped or not present
            print("Adding 'chunks' column (INTEGER)...")
            try:
                cursor.execute("ALTER TABLE \"ALL\" ADD COLUMN chunks INTEGER")
            except sqlite3.OperationalError:
                print("Column 'chunks' likely already exists, proceeding to update values.")

        
        # specific fix: ensure column affinity is checked or just update.
        
        print("Fetching ayahs...")
        cursor.execute('SELECT SURA_num, AYA_num, AYA FROM "ALL" ORDER BY SURA_num, AYA_num')
        ayahs = cursor.fetchall() # List of (sura_num, aya_num, text)

        print(f"Total ayahs to process: {len(ayahs)}")

        current_chunk_id = 1
        current_chunk_words = 0
        updates = [] # List of (chunk_id, sura_num, aya_num)
        
        for sura_num, aya_num, text in ayahs:
            num_words = count_words(text)
            
            # Logic decision: when to seal existing chunk and start new?
            start_new = False
            
            if current_chunk_words >= 15:
                # Previous chunk is big enough (>= 15).
                start_new = True
            elif current_chunk_words + num_words > 25:
                 # Adding this would exceed max preference (25).
                 # If previous chunk has content, seal it to avoid huge chunk.
                 if current_chunk_words > 0:
                     start_new = True
            
            if start_new:
                current_chunk_id += 1
                current_chunk_words = 0
            
            # Add to current
            updates.append((current_chunk_id, sura_num, aya_num))
            current_chunk_words += num_words

        print(f"Generated {current_chunk_id} chunks.")
        
        print("Updating database...")
        cursor.executemany('UPDATE "ALL" SET chunks = ? WHERE SURA_num = ? AND AYA_num = ?', updates)
        
        conn.commit()
        print("Update complete.")
        conn.close()

    except Exception as e:
        print(f"Error during update: {e}")
        import traceback
        traceback.print_exc()

if __name__ == "__main__":
    update_chunks()
