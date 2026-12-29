#!/usr/bin/env python3
"""Prepare a GitHub Contents API update while preserving the existing cask."""
import base64
import json
import re
import sys
from pathlib import Path


def validate(metadata, version, repo):
    if not re.fullmatch(r"jasperyue/[A-Za-z0-9][A-Za-z0-9._-]*", repo):
        raise ValueError("Invalid release repository")
    if not re.fullmatch(r"\d+\.\d+\.\d+", version):
        raise ValueError("Invalid release version")
    content = base64.b64decode(metadata["content"]).decode("utf-8")
    if re.findall(r'^cask "([^"]+)" do$', content, re.M) != ["jin"]:
        raise ValueError("Unexpected cask")
    expected_url = f"https://github.com/{repo}/releases/download/" + "v#{version}/Jin-#{version}-arm64.dmg"
    if re.findall(r'^  url "([^"]+)"$', content, re.M) != [expected_url]:
        raise ValueError("Unexpected release URL; review the cask before publishing")
    if re.findall(r'^  app "([^"]+)"$', content, re.M) != ["Jin.app"]:
        raise ValueError("Unexpected cask app name")
    if len(re.findall(r'^  sha256 "[0-9a-f]{64}"$', content, re.M)) != 1:
        raise ValueError("Expected one SHA-256")
    current = re.findall(r'^  version "([^"]+)"$', content, re.M)
    if len(current) != 1 or not re.fullmatch(r"\d+\.\d+\.\d+", current[0]):
        raise ValueError("Expected one numeric cask version")
    if tuple(map(int, current[0].split("."))) > tuple(map(int, version.split("."))):
        raise ValueError("Refusing to downgrade the tap")
    return content, current[0]


def prepare(metadata, version, sha, repo):
    if not re.fullmatch(r"[0-9a-f]{64}", sha):
        raise ValueError("Invalid SHA-256")
    content, current = validate(metadata, version, repo)
    updated = re.sub(r'^  version "[^"]+"$', f'  version "{version}"', content, flags=re.M)
    updated = re.sub(r'^  sha256 "[0-9a-f]{64}"$', f'  sha256 "{sha}"', updated, flags=re.M)
    if current == version and updated != content:
        raise ValueError("Same version has a different checksum; publish a new version")
    payload = None if updated == content else {
        "message": f"Update Jin to {version}",
        "content": base64.b64encode(updated.encode("utf-8")).decode("ascii"),
        "sha": metadata["sha"],
    }
    return updated, payload


if __name__ == "__main__":
    metadata_file, version, repo, *args = sys.argv[1:]
    metadata = json.loads(Path(metadata_file).read_text())
    if args == ["--check"]:
        validate(metadata, version, repo)
        sys.exit(0)
    sha, cask_file, payload_file = args
    updated, payload = prepare(metadata, version, sha, repo)
    Path(cask_file).write_text(updated)
    if payload is not None:
        Path(payload_file).write_text(json.dumps(payload))
