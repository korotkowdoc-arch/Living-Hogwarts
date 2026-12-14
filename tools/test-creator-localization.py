import importlib.util
from pathlib import Path
import tempfile
import json

root = Path(__file__).parent
spec = importlib.util.spec_from_file_location("merge_loc", root / "creator-kit-localization.py")
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)
source = {"lh_intro": "Привет", "lh_title": "Школа"}
template = {"data": {"lh_seed": "seed", "existing": "keep"}}
result = module.merge(template, source, "lh_seed", "seed")
assert result["data"]["existing"] == "keep"
assert result["data"]["lh_intro"] == "Привет" and "lh_intro" not in template["data"]
assert module.merge(result, source, "lh_seed", "seed") == result
rows = {"data": [{"ID": "lh_seed", "Text": "seed"}, {"ID": "other", "Text": "keep"}]}
out = module.merge(rows, source, "lh_seed", "seed")
assert {"ID": "lh_title", "Text": "Школа"} in out["data"]
for bad in ({"a": {"lh_seed": "seed"}, "b": {"lh_seed": "seed"}}, {"data": {"lh_seed": "seed", "lh_intro": "different"}}, {"data": [{"ID": "lh_seed", "Text": "seed", "Guid": "duplicate"}]}):
    try:
        module.merge(bad, source, "lh_seed", "seed")
        raise AssertionError("Unsafe template accepted")
    except ValueError:
        pass
print("PASS: actual schema seed, non-destructive merge, idempotency, ambiguous and conflicting rejection")
