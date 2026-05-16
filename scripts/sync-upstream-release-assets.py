#!/usr/bin/env python3
"""Mirror the latest upstream GitHub Release assets into this repository."""

import json
import os
import pathlib
import shutil
import subprocess
import urllib.error
import urllib.parse
import urllib.request


TOKEN = os.environ["GITHUB_TOKEN"]
UPSTREAM = os.environ.get("UPSTREAM_REPOSITORY", "MHSanaei/3x-ui")
TARGET = os.environ.get("GITHUB_REPOSITORY", "KUAILESHANGWEI/3-xui")
API = "https://api.github.com"


def request(url, method="GET", data=None, extra_headers=None):
    encoded = None if data is None else json.dumps(data).encode()
    req = urllib.request.Request(url, data=encoded, method=method)
    req.add_header("Accept", "application/vnd.github+json")
    req.add_header("Authorization", f"Bearer {TOKEN}")
    req.add_header("X-GitHub-Api-Version", "2022-11-28")
    if data is not None:
        req.add_header("Content-Type", "application/json")
    for key, value in (extra_headers or {}).items():
        req.add_header(key, value)

    with urllib.request.urlopen(req) as resp:
        body = resp.read()
        return None if not body else json.loads(body)


def main():
    latest = request(f"{API}/repos/{UPSTREAM}/releases/latest")
    tag = latest["tag_name"]
    name = latest.get("name") or tag
    body = latest.get("body") or f"Mirrored from https://github.com/{UPSTREAM}/releases/tag/{tag}"

    try:
        target_release = request(f"{API}/repos/{TARGET}/releases/tags/{tag}")
    except urllib.error.HTTPError as exc:
        if exc.code != 404:
            raise
        target_release = request(
            f"{API}/repos/{TARGET}/releases",
            method="POST",
            data={
                "tag_name": tag,
                "name": name,
                "body": body,
                "draft": False,
                "prerelease": bool(latest.get("prerelease")),
            },
        )

    existing = {asset["name"] for asset in target_release.get("assets", [])}
    download_dir = pathlib.Path("release-assets")
    if download_dir.exists():
        shutil.rmtree(download_dir)
    download_dir.mkdir()

    for asset in latest.get("assets", []):
        asset_name = asset["name"]
        if asset_name in existing:
            print(f"skip existing asset: {asset_name}")
            continue

        dest = download_dir / asset_name
        print(f"download {asset_name}")
        req = urllib.request.Request(asset["url"])
        req.add_header("Accept", "application/octet-stream")
        req.add_header("Authorization", f"Bearer {TOKEN}")
        with urllib.request.urlopen(req) as resp, dest.open("wb") as fh:
            shutil.copyfileobj(resp, fh)

        upload_url = target_release["upload_url"].split("{", 1)[0]
        upload = f"{upload_url}?name={urllib.parse.quote(asset_name)}"
        print(f"upload {asset_name}")
        subprocess.run(
            [
                "curl",
                "-fsSL",
                "-X",
                "POST",
                "-H",
                "Accept: application/vnd.github+json",
                "-H",
                f"Authorization: Bearer {TOKEN}",
                "-H",
                "Content-Type: application/octet-stream",
                "--data-binary",
                f"@{dest}",
                upload,
            ],
            check=True,
        )

    print(f"synced latest upstream release {tag}")


if __name__ == "__main__":
    main()
