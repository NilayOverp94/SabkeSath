#!/usr/bin/env python3
"""Automate SabkeSath versioned Android releases after every 5-6 changes.

Usage:
  python3 scripts/release.py --check         # Show changes since last v* tag
  python3 scripts/release.py --if-due        # Release only if >= 5 commits since last tag
  python3 scripts/release.py --version v1.5  # Release explicit tag now
  python3 scripts/release.py --dry-run       # Preview next tag & changelog without modifying anything

Auth:
  Uses GH_TOKEN env var if set, otherwise reads the existing git HTTPS
  credential from `git credential fill` in memory (never printed or saved).
"""

from __future__ import annotations

import argparse
import json
import os
import re
import subprocess
import sys
import urllib.error
import urllib.request
from pathlib import Path

REPO = "NilayOverp94/SabkeSath"
ROOT = Path(__file__).resolve().parent.parent
PUBSPEC = ROOT / "pubspec.yaml"
APK_PATH = ROOT / "build" / "app" / "outputs" / "flutter-apk" / "app-release.apk"
CONFIG_FILE = ROOT / "config" / "supabase.public.json"
DEFAULT_MIN_CHANGES = 5

SECRET_PATTERNS = [
    r"sb_secret_[A-Za-z0-9_-]+",
    r"service_role",
    r"sms_[a-f0-9]{16,}",
    r"ghp_[A-Za-z0-9]{20,}",
    r"github_pat_[A-Za-z0-9_]{20,}",
    r"OTP_GATEWAY_KEY\s*=\s*['\"]?[^\s'\"]+",
    r"FCM_ACCESS_TOKEN\s*=\s*['\"]?[^\s'\"]+",
    r"BEGIN [A-Z ]*PRIVATE KEY",
    r"upi://pay\?pa=[A-Za-z0-9._-]+@[A-Za-z0-9]+",
]


def run(cmd: list[str], *, capture: bool = False, check: bool = True, input_text: str | None = None) -> str:
    env = os.environ.copy()
    flutter_bin = str(Path.home() / "development" / "flutter" / "bin")
    if flutter_bin not in env.get("PATH", ""):
        env["PATH"] = f"{flutter_bin}:{env.get('PATH', '')}"
    res = subprocess.run(
        cmd,
        cwd=ROOT,
        env=env,
        input=input_text,
        text=True,
        capture_output=capture,
        check=check,
    )
    return res.stdout.strip() if capture else ""


def get_latest_tag() -> str | None:
    out = run(["git", "tag", "--list", "v*", "--sort=-v:refname"], capture=True)
    tags = [t for t in out.splitlines() if re.fullmatch(r"v\d+\.\d+", t)]
    return tags[0] if tags else None


def next_minor_tag(latest: str | None) -> str:
    if not latest:
        return "v1.0"
    major, minor = latest[1:].split(".")
    return f"v{major}.{int(minor) + 1}"


def commits_since(tag: str | None) -> list[str]:
    rev = f"{tag}..HEAD" if tag else "HEAD"
    out = run(["git", "log", rev, "--no-merges", "--pretty=format:- %s (`%h`)"], capture=True)
    return [line for line in out.splitlines() if line.strip()]


def bump_pubspec(tag: str) -> None:
    major, minor = tag[1:].split(".")
    text = PUBSPEC.read_text(encoding="utf-8")
    m = re.search(r"^version:\s*(\d+)\.(\d+)\.(\d+)\+(\d+)\s*$", text, re.MULTILINE)
    if not m:
        raise SystemExit("Could not find standard version line in pubspec.yaml")
    next_build = int(m.group(4)) + 1
    new_version = f"version: {major}.{minor}.0+{next_build}"
    PUBSPEC.write_text(
        re.sub(r"^version:.*$", new_version, text, count=1, flags=re.MULTILINE),
        encoding="utf-8",
    )
    print(f"Updated pubspec.yaml -> {new_version}")


def secret_check_tracked(since_tag: str | None) -> None:
    rev = f"{since_tag}..HEAD" if since_tag else "HEAD"
    log_diff = run(["git", "diff", rev, "--unified=0"], capture=True) if since_tag else ""
    staged = run(["git", "diff", "--cached", "--unified=0"], capture=True)
    combined = f"{log_diff}\n{staged}"
    for pat in SECRET_PATTERNS:
        if re.search(pat, combined, re.IGNORECASE):
            raise SystemExit(f"SECRET_CHECK_FAILED: matched pattern {pat!r}")
    print("Secret check passed.")


def verify_anon_config() -> None:
    import base64
    cfg = json.loads(CONFIG_FILE.read_text(encoding="utf-8"))
    key = cfg.get("SUPABASE_ANON_KEY", "")
    parts = key.split(".")
    if len(parts) == 3:
        padded = parts[1] + "=" * (-len(parts[1]) % 4)
        payload = json.loads(base64.urlsafe_b64decode(padded))
        if payload.get("role") != "anon":
            raise SystemExit("CONFIG_CHECK_FAILED: SUPABASE_ANON_KEY must have JWT role 'anon'.")
    if not (ROOT / "android" / "key.properties").exists():
        raise SystemExit("SIGNING_CHECK_FAILED: Missing android/key.properties.")


def get_github_token() -> str:
    token = os.environ.get("GH_TOKEN") or os.environ.get("GITHUB_TOKEN")
    if token:
        return token
    out = run(
        ["git", "credential", "fill"],
        input_text="protocol=https\nhost=github.com\n\n",
        capture=True,
    )
    for line in out.splitlines():
        if line.startswith("password="):
            return line.split("=", 1)[1]
    raise SystemExit("No GitHub token found in GH_TOKEN or git credential helper.")


def gh_request(method: str, url: str, token: str, data: bytes | None = None, content_type: str = "application/json") -> dict:
    headers = {
        "Authorization": f"Bearer {token}",
        "Accept": "application/vnd.github+json",
        "X-GitHub-Api-Version": "2022-11-28",
        "User-Agent": "SabkeSath-Release-Script",
    }
    if data is not None:
        headers["Content-Type"] = content_type
        headers["Content-Length"] = str(len(data))
    req = urllib.request.Request(url, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=180) as resp:
            return json.loads(resp.read().decode("utf-8"))
    except urllib.error.HTTPError as e:
        detail = e.read().decode("utf-8", "replace")[:400]
        raise SystemExit(f"GitHub API HTTP {e.code} on {method} {url}: {detail}")


def main() -> None:
    parser = argparse.ArgumentParser(description="SabkeSath automated GitHub APK release tool")
    parser.add_argument("--check", action="store_true", help="Report commits since latest tag")
    parser.add_argument("--if-due", action="store_true", help="Only publish if >= min-changes commits landed")
    parser.add_argument("--min-changes", type=int, default=DEFAULT_MIN_CHANGES)
    parser.add_argument("--version", dest="tag", help="Explicit tag (e.g. v1.5)")
    parser.add_argument("--dry-run", action="store_true", help="Preview tag & notes without building/pushing")
    args = parser.parse_args()

    latest = get_latest_tag()
    changes = commits_since(latest)
    target_tag = args.tag or next_minor_tag(latest)

    print(f"Latest tag: {latest or 'none'}")
    print(f"Changes since {latest or 'start'}: {len(changes)} (threshold: {args.min_changes})")
    for line in changes:
        print(f"  {line}")

    if args.check:
        return

    if args.if_due and len(changes) < args.min_changes:
        print(f"Not due yet ({len(changes)}/{args.min_changes} changes). Skipping release.")
        return

    if not CONFIG_FILE.exists():
        raise SystemExit(f"Missing {CONFIG_FILE}. Cannot build release APK.")

    status = run(["git", "status", "--porcelain"], capture=True)
    if status and not args.dry_run:
        raise SystemExit("Working tree is dirty. Commit or stash changes before running release.py.")

    changelog = "\n".join(changes) if changes else "- Maintenance and build updates."
    notes = f"""## SabkeSath {target_tag}

### What's Changed
{changelog}

### Build Info
- Android `arm64-v8a` release APK (obfuscated, tree-shaken icons)
- Generated automatically via `scripts/release.py`
"""

    if args.dry_run:
        print(f"\n[DRY RUN] Would release {target_tag} as SabkeSath.{target_tag}.apk:\n{notes}")
        return

    verify_anon_config()
    bump_pubspec(target_tag)
    secret_check_tracked(latest)
    run(["flutter", "analyze"])
    run(["flutter", "test"])

    run(["git", "add", "pubspec.yaml"])
    run(["git", "commit", "-m", f"chore(release): bump version to {target_tag}"])

    run([
        "flutter", "build", "apk", "--release",
        "--target-platform=android-arm64",
        "--obfuscate",
        "--split-debug-info=build/debug-info",
        f"--dart-define-from-file={CONFIG_FILE}",
    ])

    if not APK_PATH.exists():
        raise SystemExit(f"APK not found at {APK_PATH}")

    run(["git", "tag", "-a", target_tag, "-m", f"SabkeSath {target_tag}"])
    run(["git", "push", "origin", "main", target_tag])

    token = get_github_token()
    release = gh_request(
        "POST",
        f"https://api.github.com/repos/{REPO}/releases",
        token,
        data=json.dumps({
            "tag_name": target_tag,
            "target_commitish": "main",
            "name": target_tag,
            "body": notes,
            "draft": False,
            "prerelease": False,
        }).encode("utf-8"),
    )

    asset_name = f"SabkeSath.{target_tag}.apk"
    upload_url = release["upload_url"].split("{", 1)[0] + f"?name={asset_name}"
    apk_bytes = APK_PATH.read_bytes()
    asset = gh_request(
        "POST",
        upload_url,
        token,
        data=apk_bytes,
        content_type="application/vnd.android.package-archive",
    )

    print(f"Published {release['html_url']}")
    print(f"Uploaded {asset['name']} ({asset['size']} bytes)")
    print(f"Download: {asset['browser_download_url']}")


if __name__ == "__main__":
    main()
