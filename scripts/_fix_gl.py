import json
from pathlib import Path

fixes = {
    "microsoftMailbox": "Microsoft (Outlook · Microsoft 365)",
    "googleMailbox": "Conta de Google (Gmail)",
    "icloudMailbox": "Correo iCloud",
    "yahooMailbox": "Correo Yahoo",
    "aolMailbox": "Correo AOL",
    "zohoMailbox": "Correo Zoho",
}
for name in ("gl.json", "gl.fill.json"):
    path = Path("i18n") / name
    data = json.loads(path.read_text(encoding="utf-8"))
    data.update({k: v for k, v in fixes.items() if k in data})
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print("patched", name)
