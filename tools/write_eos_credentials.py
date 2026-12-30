#!/usr/bin/env python3
"""Create the ignored EOS config consumed by the Android export."""
import json
import os
from pathlib import Path


FIELDS = (
    "EOS_PRODUCT_ID",
    "EOS_SANDBOX_ID",
    "EOS_DEPLOYMENT_ID",
    "EOS_CLIENT_ID",
    "EOS_CLIENT_SECRET",
)


def main() -> None:
    values = {key: os.environ.get(key, "") for key in FIELDS}
    missing = [key for key, value in values.items() if not value]
    if missing:
        raise SystemExit("Missing GitHub Actions secrets: " + ", ".join(missing))
    if any(any(ord(char) < 32 for char in value) for value in values.values()):
        raise SystemExit("EOS values must not contain control characters.")

    lines = ["[eos]", 'product_name = "Blue Striker"']
    lines.extend(
        f'{key.removeprefix("EOS_").lower()} = {json.dumps(value)}'
        for key, value in values.items()
    )
    Path("eos_credentials.cfg").write_text("\n".join(lines) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
