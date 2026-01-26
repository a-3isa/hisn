import sqlite3

db_path = r'd:\\hisn\\assets\\content\\Quraan.sqlite'

def inspect_schema():
    try:
        conn = sqlite3.connect(db_path)
        cursor = conn.cursor()
        
        # Get list of tables
        cursor.execute("SELECT name FROM sqlite_master WHERE type='table';")
        tables = cursor.fetchall()
        print(f"Tables: {tables}")
        
        for table in tables:
            table_name = table[0]
            print(f"\nSchema for table: {table_name}")
            # Quote the table name to handle keywords like 'ALL'
            cursor.execute(f'PRAGMA table_info("{table_name}")')
            columns = cursor.fetchall()
            for col in columns:
                print(col)
                
        conn.close()
    except Exception as e:
        print(f"Error: {e}")

if __name__ == "__main__":
    inspect_schema()
