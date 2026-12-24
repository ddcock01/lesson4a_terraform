import argparse
import json
import sys
from urllib.request import urlopen
from urllib.parse import urlsplit


def get_json(base, path):
    with urlopen(base + path, timeout=15) as response:
        if response.status != 200:
            raise ValueError(f"{path}: HTTP {response.status}")
        if urlsplit(response.geturl()).netloc != urlsplit(base).netloc:
            raise ValueError(f"{path}: unexpected redirect")
        return json.load(response)


def contains_account(value, expected):
    if isinstance(value, dict):
        return any(
            (key in {"account_id", "accountId", "ACCOUNT_ID"}
             and str(item) == expected)
            or contains_account(item, expected)
            for key, item in value.items()
        )
    if isinstance(value, list):
        return any(contains_account(item, expected) for item in value)
    return False


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("url")
    args = parser.parse_args()
    base = args.url.rstrip("/")
    parsed = urlsplit(base)
    if parsed.scheme not in {"http", "https"} or not parsed.hostname or parsed.username or parsed.password or parsed.path or parsed.query or parsed.fragment:
        parser.error("Supply the authorized application base URL only")
    try:
        status = get_json(base, "/status")
        if not isinstance(status, dict) or not status:
            raise ValueError("Unexpected status response")
        print("PASS: status endpoint returned JSON object; inspect health fields")
        spec = get_json(base, "/openapi.json")
        paths = spec["paths"]
        for path, method in [("/status", "get"), ("/accounts/{account_id}", "get"), ("/payments", "post"), ("/transactions", "get")]:
            if method not in paths.get(path, {}):
                raise ValueError(f"Missing API operation: {method} {path}")
        print("PASS: expected API operations present")
        account = get_json(base, "/accounts/100001")
        if not contains_account(account, "100001"):
            raise ValueError("Account identity not confirmed; inspect actual response schema")
        print("PASS: synthetic account identity confirmed")
        print("PASS: read-only HTTP checks; business and infrastructure review still required")
        return 0
    except (OSError, ValueError, KeyError, TypeError) as exc:
        print(f"FAIL: {type(exc).__name__}: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())