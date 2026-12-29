"""Upload CSVs to the GK_INCOMING stage.  Usage: python setup/upload_data.py [file.csv ...]
With no arguments, uploads the three good sample files."""
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "snowpark"))
from gatekeeper import COMMON, get_session

files = [Path(f).resolve() for f in sys.argv[1:]] or [
    ROOT / "data" / f"{n}.csv" for n in ("patient_admissions", "treatment_records", "insurance_claims")]
session = get_session()
for f in files:
    # auto_compress must be off: the gatekeeper only picks up names ending in .csv
    r = session.file.put(f.as_posix(), f"@{COMMON['incoming_stage']}", auto_compress=False, overwrite=True)
    print(f.name, r[0].status)
session.close()
