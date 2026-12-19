"""Replace the draft MSIX only. Does not commit and does not rewrite listings.

  py packaging/replace_msix.py
"""

from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from certify_submission import MSIX, attach_msix, log, upload_zip
from submit_app import APP_ID, Client, get_token


def main() -> int:
    if not MSIX.is_file():
        raise SystemExit(f"MSIX missing: {MSIX}")
    client = Client(get_token())
    app = client.get(f"/applications/{APP_ID}")
    pend = (app.get("pendingApplicationSubmission") or {}).get("id")
    if not pend:
        raise SystemExit("no pending submission")
    log(f"Submission {pend}")
    sub = client.get(f"/applications/{APP_ID}/submissions/{pend}")
    attach_msix(sub, MSIX)
    client.put(f"/applications/{APP_ID}/submissions/{pend}", sub)
    sub = client.get(f"/applications/{APP_ID}/submissions/{pend}")
    url = sub["fileUploadUrl"]
    log(f"Uploading {MSIX.name} ({MSIX.stat().st_size} bytes)")
    upload_zip(url, [(MSIX.name, MSIX)])
    log("Package uploaded. Resubmit from Partner Center.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
