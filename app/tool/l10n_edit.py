"""Keeps app_en.arb and app_nb.arb in step.

  python3 app/tool/l10n_edit.py set.json     # {"key": ["English", "Norsk", {"param": "int"}]}
  python3 app/tool/l10n_edit.py --prune      # drop keys no Dart file uses
"""
import json, pathlib, re, sys

L10N = pathlib.Path(__file__).resolve().parent.parent / "lib" / "l10n"
EN, NB = L10N / "app_en.arb", L10N / "app_nb.arb"
en, nb = json.loads(EN.read_text()), json.loads(NB.read_text())

if sys.argv[1] == "--prune":
    src = "\n".join(p.read_text() for p in L10N.parent.rglob("*.dart") if not p.name.startswith("app_localizations"))
    for k in [k for k in en if not k.startswith("@") and not re.search(rf"\.{k}\b", src)]:
        print("dropped", k)
        for d in (en, nb):
            d.pop(k, None)
            d.pop("@" + k, None)
else:
    for k, v in json.loads(pathlib.Path(sys.argv[1]).read_text()).items():
        en[k], nb[k] = v[0], v[1]
        en.pop("@" + k, None)
        if len(v) > 2:
            en["@" + k] = {"placeholders": {p: {"type": t} for p, t in v[2].items()}}
for path, d in ((EN, en), (NB, nb)):
    path.write_text(json.dumps(d, ensure_ascii=False, indent=2) + "\n")
