#!/usr/bin/env python3
"""
Generate assets/content/quran_content_index.json from assets/content/Quraan.sqlite.

Schema (Quraan.sqlite):
  id        INTEGER  (1-based, sequential, linear index = id - 1)
  SURA_num  INTEGER  surah number (1-114)
  SURA      TEXT     surah name (unused here)
  AYA_num   INTEGER  ayah number within surah
  AYA       TEXT     Arabic verse text
  page      INTEGER  Mushaf page (1-604)
  chunks    INTEGER  chunk group id (contiguous rows with same chunks value = one chunk)

Output JSON structure:
{
  "verses": [[surahNum, ayahNum, page, chunkIndex], ...],  // 6236 entries, index = id-1
  "chunks": [
    {"s1":s,"a1":a,"s2":s,"a2":a,"i1":startLinearIdx,"i2":endLinearIdx,"t":"arabic text"},
    ...
  ]  // 4237 entries
}

chunk text format: verse + " ﴿num﴾ " for each verse (Arabic-Indic or Arabic digits as ornamental parens)
Unicode: ﴿ = ﴿, ﴾ = ﴾
"""

import sqlite3
import json
import os
import re
import sys

DB_PATH = os.path.join(os.path.dirname(__file__), '..', 'assets', 'content', 'Quraan.sqlite')
OUT_PATH = os.path.join(os.path.dirname(__file__), '..', 'assets', 'content', 'quran_content_index.json')

_ARABIC_INDIC = '٠١٢٣٤٥٦٧٨٩'

def to_arabic_digits(n: int) -> str:
    """Mirror Kotlin toArabicDigits(): replace each ASCII digit with Arabic-Indic."""
    return ''.join(_ARABIC_INDIC[int(d)] for d in str(n))

# Mirror Kotlin: strip trailing whitespace / ornamental parens / digits from verse text
_TRAILING_NOISE = re.compile(r'[\s﴿﴾0-9٠-٩\(\)\[\]]+$')

def strip_trailing_noise(text: str) -> str:
    return _TRAILING_NOISE.sub('', text)

def build_verse_marker(ayah_num: int) -> str:
    # Kotlin: sb.append(text).append(" ﴿$numStr﴾ ")
    return ' ﴿' + to_arabic_digits(ayah_num) + '﴾ '

def main():
    if not os.path.exists(DB_PATH):
        print(f'ERROR: Database not found at {DB_PATH}', file=sys.stderr)
        sys.exit(1)

    conn = sqlite3.connect(DB_PATH)
    conn.row_factory = sqlite3.Row
    cur = conn.cursor()

    # Load all rows ordered by id
    cur.execute('SELECT id, SURA_num, AYA_num, AYA, page, chunks FROM [ALL] ORDER BY id ASC')
    rows = cur.fetchall()
    conn.close()

    total = len(rows)
    print(f'Loaded {total} verses from database')

    verses = []   # [[surah, ayah, page, chunkIndex], ...]
    chunks = []   # [{"s1":...,"a1":...,"s2":...,"a2":...,"i1":...,"i2":...,"t":"..."}, ...]

    chunk_index = -1
    current_chunk_id = None
    chunk_verses = []  # list of (linear_idx, surah, ayah, text)

    def finalize_chunk():
        nonlocal chunk_index
        if not chunk_verses:
            return
        # Build combined text: verse + marker for each verse, then trim (mirrors Kotlin sb.toString().trim())
        combined = ''.join(vt + build_verse_marker(an) for _, _, an, vt in chunk_verses).strip()

        s1 = chunk_verses[0][1]
        a1 = chunk_verses[0][2]
        s2 = chunk_verses[-1][1]
        a2 = chunk_verses[-1][2]
        i1 = chunk_verses[0][0]
        i2 = chunk_verses[-1][0]
        chunks.append({'s1': s1, 'a1': a1, 's2': s2, 'a2': a2, 'i1': i1, 'i2': i2, 't': combined})

    for row in rows:
        linear_idx = row['id'] - 1  # 0-based
        surah = row['SURA_num']
        ayah = row['AYA_num']
        page = row['page']
        chunk_id = row['chunks']
        verse_text = row['AYA'] or ''

        if chunk_id != current_chunk_id:
            # Finalize previous chunk
            finalize_chunk()
            chunk_verses = []
            current_chunk_id = chunk_id
            chunk_index += 1

        clean_text = strip_trailing_noise(verse_text)
        chunk_verses.append((linear_idx, surah, ayah, clean_text))
        verses.append([surah, ayah, page, chunk_index, clean_text])

    # Finalize last chunk
    finalize_chunk()

    print(f'Built {len(verses)} verse entries')
    print(f'Built {len(chunks)} chunk entries')

    result = {'verses': verses, 'chunks': chunks}

    with open(OUT_PATH, 'w', encoding='utf-8') as f:
        json.dump(result, f, ensure_ascii=False, separators=(',', ':'))

    size_kb = os.path.getsize(OUT_PATH) / 1024
    print(f'Written to {OUT_PATH} ({size_kb:.1f} KB)')

if __name__ == '__main__':
    main()
