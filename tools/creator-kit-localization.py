"""Merge authored strings into a COPY of the actual editor-generated LocDirect JSON.
No guessed file format. Add one seed key/value in the editor first. Ambiguity
(e.g. multiple languages) is refused instead of rewriting unknown structures.
"""
import argparse
import copy
import json
import re
from pathlib import Path

def unique_object(pairs):
    out = {}
    for k, v in pairs:
        if k in out:
            raise ValueError("Duplicate JSON key: " + k)
        out[k] = v
    return out

def load(path):
    return json.loads(Path(path).read_text(encoding="utf-8-sig"), object_pairs_hook=unique_object)

def merge(template, strings, seed_key, seed_text):
    if not isinstance(strings, dict) or not strings:
        raise ValueError("Expected localization source object")
    if seed_key in strings or not all(re.fullmatch(r"lh_[a-z0-9_]+", k) and isinstance(v, str) and v for k, v in strings.items()):
        raise ValueError("Invalid authored localization keys")
    root = copy.deepcopy(template)
    candidates = []
    def walk(v):
        if isinstance(v, dict):
            if seed_key in v and v[seed_key] == seed_text:
                candidates.append(("map", v))
            for child in v.values():
                walk(child)
        elif isinstance(v, list):
            for row in v:
                if isinstance(row, dict):
                    keys = [k for k, x in row.items() if x == seed_key]
                    texts = [k for k, x in row.items() if x == seed_text]
                    if len(keys) == 1 and len(texts) == 1 and keys[0] != texts[0]:
                        candidates.append(("rows", v, row, keys[0], texts[0]))
                walk(row)
    walk(root)
    if len(candidates) != 1:
        raise ValueError("Cannot uniquely identify actual editor localization schema")
    c = candidates[0]
    if c[0] == "map":
        node = c[1]
        for k, text in strings.items():
            if k in node and node[k] != text:
                raise ValueError("Conflicting existing localization: " + k)
            node[k] = text
    else:
        _, rows, seed, id_field, text_field = c
        existing = {}
        for row in rows:
            if not isinstance(row, dict) or not isinstance(row.get(id_field), str):
                raise ValueError("Mixed localization row schema")
            if row[id_field] in existing:
                raise ValueError("Duplicate existing localization row")
            existing[row[id_field]] = row
        # Cloning arbitrary per-entry fields could create a duplicate GUID.
        if set(seed) != {id_field, text_field}:
            raise ValueError("Additional per-entry fields need an explicit editor schema")
        for k, text in strings.items():
            if k in existing:
                if existing[k].get(text_field) != text:
                    raise ValueError("Conflicting existing localization: " + k)
            else:
                rows.append({id_field: k, text_field: text})
    return root

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--template", required=True, type=Path)
    p.add_argument("--source", required=True, type=Path)
    p.add_argument("--output", required=True, type=Path)
    p.add_argument("--seed-key", default="lh_seed")
    p.add_argument("--seed-text", default="Living Hogwarts localization seed")
    args = p.parse_args()
    result = merge(load(args.template), load(args.source), args.seed_key, args.seed_text)
    with args.output.open("x", encoding="utf-8", newline="\n") as f:
        json.dump(result, f, ensure_ascii=False, indent=2)
        f.write("\n")
    print("New localization copy written. Apply through the editor, not in the live game.")

if __name__ == "__main__":
    main()
