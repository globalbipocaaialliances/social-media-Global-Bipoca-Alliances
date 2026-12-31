#!/usr/bin/env python3
"""
Idempotent archival import of the complete legacy Bipoca workbook into the
existing public legacy-staging tables. Does NOT create Auth accounts, activate
old sessions, or publish any legacy record into core_* tables.
"""
import argparse
import datetime as dt
import json
import os
import re
import sys
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

from openpyxl import load_workbook

PROJECT_URL = os.environ.get("SUPABASE_URL", "https://snqrxllemmnbypkilsbl.supabase.co").rstrip("/")
SERVICE_KEY = os.environ.get("SUPABASE_SERVICE_ROLE_KEY")
BATCH_SIZE = 100

def snake(name):
    return re.sub(r"(?<!^)(?=[A-Z])", "_", name).lower()

def clean(value):
    if isinstance(value, (dt.datetime, dt.date)):
        return value.isoformat()
    if isinstance(value, dt.time):
        return value.isoformat()
    if isinstance(value, bytes):
        return value.hex()
    return value

def request_upsert(table, rows):
    url = f"{PROJECT_URL}/rest/v1/{urllib.parse.quote(table)}?on_conflict=legacy_id"
    body = json.dumps(rows, ensure_ascii=False, separators=(",", ":"), default=clean).encode("utf-8")
    req = urllib.request.Request(url, data=body, method="POST", headers={
        "apikey": SERVICE_KEY,
        "Authorization": f"Bearer {SERVICE_KEY}",
        "Content-Type": "application/json",
        "Prefer": "resolution=merge-duplicates,return=minimal",
    })
    try:
        with urllib.request.urlopen(req, timeout=90) as response:
            return response.status
    except urllib.error.HTTPError as exc:
        detail = exc.read().decode("utf-8", "replace")
        raise RuntimeError(f"{table}: HTTP {exc.code}: {detail[:1200]}") from exc

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("workbook", help="Path to SOCIALMEDIA BIPOCA AI SOCIAL DATA BASE.xlsx")
    parser.add_argument("--dry-run", action="store_true", help="Validate and count without writing")
    args = parser.parse_args()
    if not args.dry_run and not SERVICE_KEY:
        sys.exit("Missing SUPABASE_SERVICE_ROLE_KEY. Set it only in your local environment; never commit it.")
    if not PROJECT_URL.startswith("https://"):
        sys.exit("SUPABASE_URL must be an HTTPS project URL.")

    book = load_workbook(args.workbook, read_only=True, data_only=True)
    summary = {}
    failures = []
    for sheet in book.sheetnames:
        ws = book[sheet]
        iterator = ws.iter_rows(values_only=True)
        headers = next(iterator, None)
        if not headers:
            continue
        headers = [str(h).strip() if h is not None else "" for h in headers]
        key_col = headers[0]
        table = snake(sheet)
        batch, count = [], 0
        for row_no, values in enumerate(iterator, start=2):
            record = {headers[i]: clean(values[i]) for i in range(min(len(headers), len(values))) if headers[i]}
            if not any(v is not None for v in record.values()):
                continue
            legacy_id = record.get(key_col)
            if legacy_id is None or str(legacy_id).strip() == "":
                legacy_id = f"{sheet}:row:{row_no}"
            created = record.get("created_at") or record.get("joined_at") or record.get("issued_at")
            batch.append({
                "legacy_id": str(legacy_id),
                "legacy_payload": record,
                "legacy_created_at": clean(created) if created is not None else None,
            })
            if len(batch) >= BATCH_SIZE:
                if not args.dry_run:
                    request_upsert(table, batch)
                count += len(batch)
                batch = []
        if batch:
            if not args.dry_run:
                request_upsert(table, batch)
            count += len(batch)
        summary[sheet] = count
        print(f"{sheet}: {count}")
    print("\nTOTAL:", sum(summary.values()), "records across", len(summary), "sheets")
    if args.dry_run:
        print("DRY RUN ONLY — no database changes made.")
    else:
        print("Import complete: data remains in legacy staging; no core/auth identities were changed.")

if __name__ == "__main__":
    main()
