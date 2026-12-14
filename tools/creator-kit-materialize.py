"""Run INSIDE Creator Kit's Unreal Python editor if its scripting plugin exists.

Set LH_CK_EXPORT (export directory), LH_CK_TEMPLATE (existing MDD template in
this mod), LH_CK_DEST (existing destination folder in the same mod mount).
Dry-run by default; LH_CK_APPLY=1 duplicates and saves native assets.
LH_CK_LOCALIZED=1 only after the actual LocDirect keys have been applied.
Never overwrites existing assets or edits the template/base game.
"""
import json
import os
import re
from pathlib import Path

def get_rows(folder):
    rows = json.loads((Path(folder) / "dialogue-assets.json").read_text(encoding="utf-8"))
    if not isinstance(rows, list) or not rows or len(rows) > 256:
        raise ValueError("Invalid asset list")
    names = set()
    for row in rows:
        name, key, subtitle, duration = (row[k] for k in ("name", "key", "subtitle", "duration"))
        if not re.fullmatch(r"MDD_lh_[a-z0-9_]+", name) or not re.fullmatch(r"lh_[a-z0-9_]+", key):
            raise ValueError("Only authored names are allowed")
        if name != "MDD_" + key or name.lower() in names or not isinstance(subtitle, str) or not subtitle or not 1 <= duration <= 30:
            raise ValueError("Invalid or duplicate dialogue")
        names.add(name.lower())
    return rows

def select_property(obj, aliases):
    matches = []
    for name in aliases:
        try:
            obj.get_editor_property(name)
        except Exception:
            continue
        matches.append(name)
    if len(matches) != 1:
        raise RuntimeError("Unknown/ambiguous reflected property: " + repr(aliases))
    return matches[0]

def data_object(unreal, asset):
    # Some editor versions expose an asset directly, others a Blueprint CDO.
    if isinstance(asset, unreal.Blueprint):
        cls = asset.generated_class()
        if not cls:
            raise RuntimeError("Template Blueprint has no compiled class")
        obj = unreal.get_default_object(cls)
    else:
        obj = asset
    expected = getattr(unreal, "ModDialogueData", None)
    if expected is not None:
        if not isinstance(obj, expected):
            raise RuntimeError("Template is not ModDialogueData")
    else:
        # Without a reflected Python type, use only a direct native class.
        if obj.get_class().get_name().lower() != "moddialoguedata":
            raise RuntimeError("ModDialogueData class unavailable in this editor")
    return obj

def properties(obj):
    return {
        "no_audio": select_property(obj, ("no_audio", "b_no_audio")),
        "duration": select_property(obj, ("display_duration_override",)),
        "subtitle": select_property(obj, ("unlocalized_subtitle",)),
        "key": select_property(obj, ("loc_direct_key",)),
    }

def desired(row, localized):
    return {"no_audio": True, "duration": float(row["duration"]),
            "subtitle": row["subtitle"], "key": row["key"] if localized else ""}

def equivalent(actual, expected):
    if isinstance(expected, bool):
        return actual is expected
    if isinstance(expected, float):
        return abs(float(actual) - expected) < 0.001
    return str(actual) == expected or expected == "" and str(actual).lower() == "none"

def verify(obj, props, values):
    return all(equivalent(obj.get_editor_property(props[k]), v) for k, v in values.items())

def materialize(unreal, folder, template, dest, apply=False, localized=False):
    rows = get_rows(folder)
    lib = unreal.EditorAssetLibrary
    # Require explicit separate plugin mount, not /Game or /Engine.
    mount = template.split("/")[1] if template.startswith("/") else ""
    if not re.fullmatch(r"[A-Za-z0-9_]+", mount) or mount.lower() in ("game", "engine", "script"):
        raise ValueError("Template must be inside the actual mod plugin mount")
    if not dest.startswith("/" + mount + "/") or ".." in dest.split("/") or not lib.does_directory_exist(dest):
        raise ValueError("Destination must already exist inside the same mod")
    if not lib.does_asset_exist(template):
        raise ValueError("Native dialogue template not found")
    source = lib.load_asset(template)
    obj = data_object(unreal, source)
    props = properties(obj)
    if obj.get_editor_property(props["no_audio"]) is not True:
        raise RuntimeError("Use a text-only Mod Dialogue Data template")
    work = []
    for row in rows:
        path = dest.rstrip("/") + "/" + row["name"]
        if path.lower() == template.lower():
            raise ValueError("Refusing to overwrite template")
        values = desired(row, localized)
        if lib.does_asset_exist(path):
            target = data_object(unreal, lib.load_asset(path))
            if not verify(target, properties(target), values):
                raise RuntimeError("Existing dialogue differs, refusing overwrite: " + path)
        else:
            work.append((path, values))
    unreal.log("Living Hogwarts: %d existing identical; %d new; apply=%s" %
               (len(rows) - len(work), len(work), apply))
    if not apply:
        return len(work)
    created = []
    for path, values in work:
        if lib.does_asset_exist(path):
            raise RuntimeError("Asset appeared after validation: " + path)
        asset = lib.duplicate_asset(template, path)
        if not asset:
            raise RuntimeError("Native duplication failed: " + path)
        target = data_object(unreal, asset)
        fields = properties(target)
        for k, v in values.items():
            target.set_editor_property(fields[k], v)
        if not verify(target, fields, values):
            raise RuntimeError("Native property readback failed: " + path)
        if not lib.save_loaded_asset(asset, only_if_is_dirty=False):
            raise RuntimeError("Native asset save failed: " + path)
        created.append(path)
    unreal.log("Living Hogwarts: saved %d actual dialogue assets; cook/quest wiring still required." % len(created))
    return len(created)

def main():
    import unreal
    materialize(unreal, os.environ["LH_CK_EXPORT"], os.environ["LH_CK_TEMPLATE"],
                os.environ["LH_CK_DEST"], os.environ.get("LH_CK_APPLY") == "1",
                os.environ.get("LH_CK_LOCALIZED") == "1")

if __name__ == "__main__":
    main()
