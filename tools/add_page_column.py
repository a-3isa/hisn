#!/usr/bin/env python3
"""
Add page column and indexes to SQLite databases
Run: python tools/add_page_column.py

This script:
1. Adds a 'page' column to Quraan.sqlite based on Madani Mushaf page boundaries
2. Creates indexes on frequently queried columns for Quraan.sqlite
3. Creates indexes for hisnul_muslim.sqlite

Indexes created:
- Quraan.sqlite: idx_page (page), idx_sura (SURA_num), idx_sura_aya (SURA_num, AYA_num)
- hisnul_muslim.sqlite: idx_category (category_id)
"""

import sqlite3
import os

# Standard Madani Mushaf page boundaries
# Format: (surah, start_aya, page)
PAGE_STARTS = [
    (1, 1, 1),    # Al-Fatiha
    (2, 1, 2),    # Al-Baqarah
    (2, 6, 3), (2, 17, 4), (2, 25, 5), (2, 30, 6), (2, 38, 7),
    (2, 49, 8), (2, 58, 9), (2, 62, 10), (2, 70, 11), (2, 77, 12),
    (2, 84, 13), (2, 89, 14), (2, 94, 15), (2, 101, 16), (2, 106, 17),
    (2, 113, 18), (2, 120, 19), (2, 127, 20), (2, 135, 21), (2, 142, 22),
    (2, 146, 23), (2, 154, 24), (2, 164, 25), (2, 170, 26), (2, 177, 27),
    (2, 182, 28), (2, 187, 29), (2, 192, 30), (2, 197, 31), (2, 203, 32),
    (2, 211, 33), (2, 216, 34), (2, 220, 35), (2, 225, 36), (2, 231, 37),
    (2, 234, 38), (2, 238, 39), (2, 246, 40), (2, 249, 41), (2, 253, 42),
    (2, 257, 43), (2, 260, 44), (2, 265, 45), (2, 270, 46), (2, 275, 47),
    (2, 281, 48), (2, 284, 49),
    (3, 1, 50), (3, 10, 51), (3, 16, 52), (3, 23, 53), (3, 30, 54),
    (3, 38, 55), (3, 46, 56), (3, 53, 57), (3, 62, 58), (3, 71, 59),
    (3, 78, 60), (3, 84, 61), (3, 92, 62), (3, 101, 63), (3, 109, 64),
    (3, 116, 65), (3, 123, 66), (3, 133, 67), (3, 141, 68), (3, 149, 69),
    (3, 154, 70), (3, 159, 71), (3, 167, 72), (3, 174, 73), (3, 181, 74),
    (3, 187, 75), (3, 195, 76),
    (4, 1, 77), (4, 7, 78), (4, 12, 79), (4, 15, 80), (4, 20, 81),
    (4, 24, 82), (4, 27, 83), (4, 34, 84), (4, 38, 85), (4, 45, 86),
    (4, 52, 87), (4, 60, 88), (4, 66, 89), (4, 75, 90), (4, 80, 91),
    (4, 87, 92), (4, 92, 93), (4, 96, 94), (4, 101, 95), (4, 105, 96),
    (4, 113, 97), (4, 121, 98), (4, 128, 99), (4, 135, 100),
    (4, 141, 101), (4, 148, 102), (4, 155, 103), (4, 163, 104), (4, 171, 105),
    (5, 1, 106), (5, 6, 107), (5, 10, 108), (5, 14, 109), (5, 18, 110),
    (5, 24, 111), (5, 32, 112), (5, 37, 113), (5, 42, 114), (5, 46, 115),
    (5, 51, 116), (5, 58, 117), (5, 65, 118), (5, 71, 119), (5, 77, 120),
    (5, 83, 121), (5, 90, 122), (5, 96, 123), (5, 104, 124), (5, 109, 125),
    (5, 114, 126),
    (6, 1, 127), (6, 9, 128), (6, 19, 129), (6, 28, 130), (6, 36, 131),
    (6, 44, 132), (6, 53, 133), (6, 60, 134), (6, 68, 135), (6, 74, 136),
    (6, 82, 137), (6, 91, 138), (6, 95, 139), (6, 102, 140), (6, 111, 141),
    (6, 119, 142), (6, 125, 143), (6, 132, 144), (6, 138, 145), (6, 143, 146),
    (6, 147, 147), (6, 152, 148), (6, 158, 149),
]

# Verse counts per surah (for estimation)
SURAH_VERSES = [
    7, 286, 200, 176, 120, 165, 206, 75, 129, 109,
    123, 111, 43, 52, 99, 128, 111, 110, 98, 135,
    112, 78, 118, 64, 77, 227, 93, 88, 69, 60,
    34, 30, 73, 54, 45, 83, 182, 88, 75, 85,
    54, 53, 89, 59, 37, 35, 38, 29, 18, 45,
    60, 49, 62, 55, 78, 96, 29, 22, 24, 13,
    14, 11, 11, 18, 12, 12, 30, 52, 52, 44,
    28, 28, 20, 56, 40, 31, 50, 40, 46, 42,
    29, 19, 36, 25, 22, 17, 19, 26, 30, 20,
    15, 21, 11, 8, 8, 19, 5, 8, 8, 11,
    11, 8, 3, 9, 5, 4, 7, 3, 6, 3,
    5, 4, 5, 6
]

def get_page_for_verse(surah, aya):
    """Get the Mushaf page for a specific verse"""
    current_page = 1
    for s, a, p in PAGE_STARTS:
        if surah > s or (surah == s and aya >= a):
            current_page = p
        else:
            break
    
    # For verses beyond explicit mapping, estimate
    if current_page < 150:  # Within our explicit mapping range
        return current_page
    
    # Estimate based on verse position
    total_verses_before = sum(SURAH_VERSES[:surah-1]) + aya
    # ~10.3 verses per page on average
    return min(604, 150 + (total_verses_before - 1500) // 10)


def update_quran_database():
    """Add page column and create all indexes for Quraan.sqlite"""
    db_path = os.path.join(os.path.dirname(__file__), '..', 'assets', 'content', 'Quraan.sqlite')
    
    print(f"Opening Quran database: {db_path}")
    conn = sqlite3.connect(db_path)
    cursor = conn.cursor()
    
    # Check if page column exists
    cursor.execute("PRAGMA table_info(`ALL`)")
    columns = [col[1] for col in cursor.fetchall()]
    
    if 'page' not in columns:
        print("Adding page column...")
        cursor.execute("ALTER TABLE `ALL` ADD COLUMN page INTEGER DEFAULT 0")
    else:
        print("Page column already exists")
    
    # Get all verses
    print("Updating page numbers...")
    cursor.execute("SELECT SURA_num, AYA_num FROM `ALL` ORDER BY SURA_num, AYA_num")
    verses = cursor.fetchall()
    
    for surah, aya in verses:
        page = get_page_for_verse(surah, aya)
        cursor.execute(
            "UPDATE `ALL` SET page = ? WHERE SURA_num = ? AND AYA_num = ?",
            (page, surah, aya)
        )
    
    # Create all indexes for Quraan.sqlite
    print("Creating indexes for Quraan.sqlite...")
    
    # Index on page column (for getVersesForPage)
    print("  - Creating idx_page on page column...")
    cursor.execute("CREATE INDEX IF NOT EXISTS idx_page ON `ALL`(page)")
    
    # Index on SURA_num (for getVersesForSurah)
    print("  - Creating idx_sura on SURA_num column...")
    cursor.execute("CREATE INDEX IF NOT EXISTS idx_sura ON `ALL`(SURA_num)")
    
    # Composite index for fallback queries (SURA_num, AYA_num)
    print("  - Creating idx_sura_aya composite index...")
    cursor.execute("CREATE INDEX IF NOT EXISTS idx_sura_aya ON `ALL`(SURA_num, AYA_num)")
    
    conn.commit()
    conn.close()
    
    print("Quran database updated successfully!")
    
    # Verify
    conn = sqlite3.connect(db_path)
    cursor = conn.cursor()
    cursor.execute("SELECT page, COUNT(*) FROM `ALL` GROUP BY page ORDER BY page LIMIT 10")
    print("\nSample page distribution:")
    for page, count in cursor.fetchall():
        print(f"  Page {page}: {count} verses")
    
    # Verify indexes
    cursor.execute("SELECT name FROM sqlite_master WHERE type='index' AND tbl_name='ALL'")
    indexes = cursor.fetchall()
    print(f"\nIndexes on ALL table: {[idx[0] for idx in indexes]}")
    conn.close()


def update_hisnul_database():
    """Create indexes for hisnul_muslim.sqlite"""
    db_path = os.path.join(os.path.dirname(__file__), '..', 'assets', 'content', 'hisnul_muslim.sqlite')
    
    if not os.path.exists(db_path):
        print(f"Hisnul Muslim database not found at: {db_path}")
        return
    
    print(f"\nOpening Hisnul Muslim database: {db_path}")
    conn = sqlite3.connect(db_path)
    cursor = conn.cursor()
    
    print("Creating indexes for hisnul_muslim.sqlite...")
    
    # Index on category_id in adhkar table (for getAdhkarByCategory)
    print("  - Creating idx_category on category_id column...")
    try:
        cursor.execute("CREATE INDEX IF NOT EXISTS idx_category ON adhkar(category_id)")
        print("    Created successfully")
    except sqlite3.OperationalError as e:
        print(f"    Error: {e}")
    
    conn.commit()
    
    # Verify indexes
    cursor.execute("SELECT name FROM sqlite_master WHERE type='index'")
    indexes = cursor.fetchall()
    print(f"\nAll indexes in database: {[idx[0] for idx in indexes]}")
    
    conn.close()
    print("Hisnul Muslim database updated successfully!")


def verify_indexes():
    """Verify that all expected indexes exist in both databases"""
    print("\n" + "="*60)
    print("INDEX VERIFICATION")
    print("="*60)
    
    # Verify Quran database
    quran_path = os.path.join(os.path.dirname(__file__), '..', 'assets', 'content', 'Quraan.sqlite')
    if os.path.exists(quran_path):
        conn = sqlite3.connect(quran_path)
        cursor = conn.cursor()
        
        expected_indexes = ['idx_page', 'idx_sura', 'idx_sura_aya']
        cursor.execute("SELECT name FROM sqlite_master WHERE type='index' AND tbl_name='ALL'")
        actual_indexes = [idx[0] for idx in cursor.fetchall()]
        
        print("\nQuraan.sqlite indexes:")
        for idx in expected_indexes:
            status = "✓" if idx in actual_indexes else "✗"
            print(f"  {status} {idx}")
        
        conn.close()
    
    # Verify Hisnul Muslim database
    hisn_path = os.path.join(os.path.dirname(__file__), '..', 'assets', 'content', 'hisnul_muslim.sqlite')
    if os.path.exists(hisn_path):
        conn = sqlite3.connect(hisn_path)
        cursor = conn.cursor()
        
        expected_indexes = ['idx_category']
        cursor.execute("SELECT name FROM sqlite_master WHERE type='index'")
        actual_indexes = [idx[0] for idx in cursor.fetchall()]
        
        print("\nhisnul_muslim.sqlite indexes:")
        for idx in expected_indexes:
            status = "✓" if idx in actual_indexes else "✗"
            print(f"  {status} {idx}")
        
        conn.close()


def main():
    print("="*60)
    print("DATABASE INDEX AND PAGE COLUMN SETUP")
    print("="*60)
    
    update_quran_database()
    update_hisnul_database()
    verify_indexes()
    
    print("\n" + "="*60)
    print("DONE! All databases updated with page column and indexes.")
    print("="*60)


if __name__ == "__main__":
    main()
