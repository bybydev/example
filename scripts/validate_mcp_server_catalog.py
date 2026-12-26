#!/usr/bin/env python3
"""Validate BYOKchat's MCPServerCatalog.json against runtime schema & operational rules.

Zero third-party dependencies (Python 3 stdlib only) so agents and CI can run it
directly without building Swift packages.
"""

from __future__ import annotations

import argparse
import ipaddress
import json
import re
import sys
from datetime import date, datetime
from pathlib import Path
from urllib.parse import urlparse

MAX_PAYLOAD_BYTES = 1 * 1024 * 1024
SUPPORTED_SCHEMA_VERSION = 1

VALID_AUTH_KINDS = {"none", "bearer", "customHeader"}

FORBIDDEN_HEADERS = {
    "authorization",
    "proxy-authorization",
    "host",
    "content-length",
    "connection",
    "cookie",
    "set-cookie",
    "transfer-encoding",
}

MCP_RESERVED_HEADERS = {
    "authorization",
    "content-type",
    "accept",
    "mcp-protocol-version",
    "mcp-method",
    "mcp-name",
    "mcp-session-id",
}

MCP_RESERVED_PREFIXES = ("mcp-param-",)

DAY_RE = re.compile(r"^\d{4}-\d{2}-\d{2}$")
ISO_UTC_RE = re.compile(r"^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$")
REVISION_RE = re.compile(r"^\d{10}$")
HTTP_TOKEN_RE = re.compile(r"^[!#$%&'*+\-.^_`|~0-9A-Za-z]+$")
LOGO_ENTRY_RE = re.compile(
    r'serverID:\s*"([^"]+)"\s*,\s*assetName:\s*"([^"]+)"',
    re.DOTALL,
)


def parse_strict_day(value: object) -> date | None:
    if not isinstance(value, str) or not DAY_RE.match(value):
        return None
    try:
        parsed = datetime.strptime(value, "%Y-%m-%d").date()
    except ValueError:
        return None
    return parsed if parsed.isoformat() == value else None


def is_pos_int(value: object) -> bool:
    return isinstance(value, int) and not isinstance(value, bool) and value > 0


def is_non_empty_str(value: object) -> bool:
    return isinstance(value, str) and bool(value.strip())


def is_loopback_host(host: str) -> bool:
    lowered = host.lower().strip("[]")
    if lowered == "localhost" or lowered.endswith(".localhost"):
        return True
    try:
        return ipaddress.ip_address(lowered).is_loopback
    except ValueError:
        return False


def is_valid_endpoint(url_str: object) -> bool:
    if not isinstance(url_str, str) or not url_str.strip():
        return False
    parsed = urlparse(url_str)
    scheme = (parsed.scheme or "").lower()
    host = parsed.hostname or ""
    if not host or parsed.username is not None or parsed.password is not None or parsed.fragment:
        return False
    return scheme == "https" or (scheme == "http" and is_loopback_host(host))


def is_valid_doc_url(url_str: object) -> bool:
    if not isinstance(url_str, str) or not url_str.strip():
        return False
    parsed = urlparse(url_str)
    scheme = (parsed.scheme or "").lower()
    host = parsed.hostname or ""
    return (
        scheme == "https"
        and bool(host)
        and parsed.username is None
        and parsed.password is None
    )


def normalized_endpoint_key(url_str: str) -> str:
    parsed = urlparse(url_str)
    scheme = (parsed.scheme or "").lower()
    host = (parsed.hostname or "").lower()
    if not scheme or not host:
        return url_str.lower()
    port_suffix = ""
    if parsed.port is not None:
        is_default = (scheme == "https" and parsed.port == 443) or (
            scheme == "http" and parsed.port == 80
        )
        if not is_default:
            port_suffix = f":{parsed.port}"
    path = parsed.path or ""
    while len(path) > 1 and path.endswith("/"):
        path = path[:-1]
    if path == "/":
        path = ""
    return f"{scheme}://{host}{port_suffix}{path}"


def is_valid_header_value(value: str) -> bool:
    if not value.strip():
        return False
    for ch in value:
        code = ord(ch)
        if ch in ("\r", "\n") or (code < 0x20 and ch != "\t") or code == 0x7F:
            return False
    return True


def parse_logo_catalog(swift_path: Path) -> dict[str, str]:
    if not swift_path.is_file():
        return {}
    text = swift_path.read_text(encoding="utf-8")
    return {server_id: asset_name for server_id, asset_name in LOGO_ENTRY_RE.findall(text)}


def validate_imageset(assets_dir: Path, asset_name: str) -> str | None:
    imageset_dir = assets_dir / f"{asset_name}.imageset"
    contents_path = imageset_dir / "Contents.json"
    if not imageset_dir.is_dir() or not contents_path.is_file():
        return f"missing asset imageset {imageset_dir}"
    try:
        contents = json.loads(contents_path.read_text(encoding="utf-8"))
    except (UnicodeDecodeError, json.JSONDecodeError) as exc:
        return f"invalid JSON in {contents_path}: {exc}"
    images = contents.get("images")
    if not isinstance(images, list):
        return f"{contents_path} has no 'images' list"
    filenames = [img.get("filename") for img in images if isinstance(img, dict) and img.get("filename")]
    if not filenames:
        return f"{contents_path} references no image files"
    for fname in filenames:
        if not (imageset_dir / fname).is_file():
            return f"missing image file {imageset_dir / fname}"
    return None


def validate_catalog(
    catalog_path: Path,
    *,
    repo_root: Path | None = None,
    compare_path: Path | None = None,
    skip_logo_check: bool = False,
) -> tuple[list[str], list[str], dict[str, int]]:
    errors: list[str] = []
    warnings: list[str] = []
    stats = {
        "bytes": 0,
        "revision": 0,
        "categories": 0,
        "servers": 0,
    }

    if not catalog_path.is_file():
        return [f"Catalog file not found: {catalog_path}"], warnings, stats

    raw = catalog_path.read_bytes()
    stats["bytes"] = len(raw)
    if len(raw) > MAX_PAYLOAD_BYTES:
        errors.append(
            f"Catalog size {len(raw)} bytes exceeds maxPayloadBytes ({MAX_PAYLOAD_BYTES})."
        )

    try:
        data = json.loads(raw.decode("utf-8"))
    except (UnicodeDecodeError, json.JSONDecodeError) as exc:
        return [f"Failed to parse UTF-8 JSON: {exc}"], warnings, stats

    if not isinstance(data, dict):
        return ["Top-level JSON value must be an object."], warnings, stats

    if data.get("schemaVersion") != SUPPORTED_SCHEMA_VERSION:
        errors.append(
            f"schemaVersion must be {SUPPORTED_SCHEMA_VERSION}, got {data.get('schemaVersion')!r}."
        )

    revision = data.get("revision")
    if not is_pos_int(revision):
        errors.append(f"revision must be a positive integer, got {revision!r}.")
    else:
        stats["revision"] = revision
        if not REVISION_RE.match(str(revision)):
            warnings.append(
                f"revision {revision} does not match expected 10-digit YYYYMMDDnn format."
            )

    version = data.get("version")
    version_day = parse_strict_day(version)
    if version_day is None:
        errors.append(f"version must be a valid YYYY-MM-DD date, got {version!r}.")
    elif is_pos_int(revision) and REVISION_RE.match(str(revision)):
        expected_prefix = version_day.strftime("%Y%m%d")
        if not str(revision).startswith(expected_prefix):
            errors.append(
                f"revision {revision} date prefix does not match version {version}."
            )

    generated_at = data.get("generatedAt")
    if not isinstance(generated_at, str) or not ISO_UTC_RE.match(generated_at):
        errors.append(
            f"generatedAt must be an ISO-8601 UTC timestamp (YYYY-MM-DDTHH:MM:SSZ), got {generated_at!r}."
        )
    else:
        gen_day = parse_strict_day(generated_at[:10])
        if gen_day is None:
            errors.append(f"generatedAt has invalid calendar date: {generated_at!r}.")
        elif version_day is not None and gen_day != version_day:
            warnings.append(
                f"generatedAt date ({generated_at[:10]}) differs from version ({version})."
            )

    categories = data.get("categories")
    if not isinstance(categories, list) or not categories:
        errors.append("categories must be a non-empty list.")
        categories = []

    category_ids: set[str] = set()
    used_categories: set[str] = set()
    for idx, cat in enumerate(categories):
        ctx = f"categories[{idx}]"
        if not isinstance(cat, dict):
            errors.append(f"{ctx} must be an object.")
            continue
        cid = cat.get("id")
        if not is_non_empty_str(cid):
            errors.append(f"{ctx}.id must be a non-empty string.")
        elif cid in category_ids:
            errors.append(f"{ctx}: duplicate category id {cid!r}.")
        else:
            category_ids.add(cid)
        if not is_non_empty_str(cat.get("title")):
            errors.append(f"{ctx}.title must be a non-empty string.")
        if not is_non_empty_str(cat.get("symbolName")):
            errors.append(f"{ctx}.symbolName must be a non-empty string.")
    stats["categories"] = len(categories)

    servers = data.get("servers")
    if not isinstance(servers, list) or not servers:
        errors.append("servers must be a non-empty list.")
        servers = []

    logo_map: dict[str, str] = {}
    assets_dir: Path | None = None
    if not skip_logo_check and repo_root is not None:
        logo_map = parse_logo_catalog(
            repo_root / "Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/MCPServerCatalog.swift"
        )
        candidate_assets = repo_root / "BYOKchat/Resources/Assets.xcassets"
        if candidate_assets.is_dir():
            assets_dir = candidate_assets

    seen_server_ids: set[str] = set()
    seen_endpoints: dict[str, str] = {}

    for idx, server in enumerate(servers):
        ctx = f"servers[{idx}]"
        if not isinstance(server, dict):
            errors.append(f"{ctx} must be an object.")
            continue

        sid = server.get("id")
        if not is_non_empty_str(sid):
            errors.append(f"{ctx}.id must be a non-empty string.")
        elif sid in seen_server_ids:
            errors.append(f"{ctx}: duplicate server id {sid!r}.")
        else:
            seen_server_ids.add(sid)

        if not is_non_empty_str(server.get("name")):
            errors.append(f"{ctx}.name must be a non-empty string.")
        if not is_non_empty_str(server.get("summary")):
            errors.append(f"{ctx}.summary must be a non-empty string.")

        cat_id = server.get("categoryID")
        if not is_non_empty_str(cat_id):
            errors.append(f"{ctx}.categoryID must be a non-empty string.")
        elif cat_id not in category_ids:
            errors.append(f"{ctx}.categoryID {cat_id!r} does not match any defined category.")
        else:
            used_categories.add(cat_id)

        endpoint = server.get("endpoint")
        if not is_valid_endpoint(endpoint):
            errors.append(
                f"{ctx}.endpoint must be a credential-free https:// (or loopback http://) URL without fragment, got {endpoint!r}."
            )
        else:
            norm_key = normalized_endpoint_key(endpoint)
            if norm_key in seen_endpoints:
                errors.append(
                    f"{ctx}.endpoint duplicates normalized endpoint of server {seen_endpoints[norm_key]!r}: {norm_key!r}."
                )
            elif isinstance(sid, str):
                seen_endpoints[norm_key] = sid

        auth = server.get("authentication")
        custom_auth_header: str | None = None
        if auth is not None:
            if not isinstance(auth, dict):
                errors.append(f"{ctx}.authentication must be an object.")
            else:
                kind = auth.get("kind")
                header_name = auth.get("headerName")
                if kind not in VALID_AUTH_KINDS:
                    errors.append(
                        f"{ctx}.authentication.kind must be one of {sorted(VALID_AUTH_KINDS)}, got {kind!r}."
                    )
                elif kind in ("none", "bearer"):
                    if header_name is not None and (
                        not isinstance(header_name, str) or header_name.strip()
                    ):
                        errors.append(
                            f"{ctx}.authentication.headerName must be omitted/empty for kind {kind!r}."
                        )
                elif kind == "customHeader":
                    if not is_non_empty_str(header_name):
                        errors.append(
                            f"{ctx}.authentication.headerName is required for kind 'customHeader'."
                        )
                    else:
                        trimmed = header_name.strip()
                        if not HTTP_TOKEN_RE.match(trimmed):
                            errors.append(
                                f"{ctx}.authentication.headerName {header_name!r} is not a valid HTTP header token."
                            )
                        elif trimmed.lower() in FORBIDDEN_HEADERS:
                            errors.append(
                                f"{ctx}.authentication.headerName {header_name!r} is a forbidden transport header."
                            )
                        else:
                            custom_auth_header = trimmed.lower()

        add_headers = server.get("additionalHeaders")
        if add_headers is not None:
            if not isinstance(add_headers, dict):
                errors.append(f"{ctx}.additionalHeaders must be an object.")
            else:
                seen_header_names: set[str] = set()
                for raw_name, raw_value in add_headers.items():
                    if not isinstance(raw_name, str) or not isinstance(raw_value, str):
                        errors.append(
                            f"{ctx}.additionalHeaders keys and values must be strings."
                        )
                        continue
                    trimmed_name = raw_name.strip()
                    lower_name = trimmed_name.lower()
                    if not trimmed_name or not HTTP_TOKEN_RE.match(trimmed_name):
                        errors.append(
                            f"{ctx}.additionalHeaders invalid header name {raw_name!r}."
                        )
                    elif lower_name in FORBIDDEN_HEADERS:
                        errors.append(
                            f"{ctx}.additionalHeaders header {raw_name!r} is a forbidden transport header."
                        )
                    elif lower_name in MCP_RESERVED_HEADERS or any(
                        lower_name.startswith(p) for p in MCP_RESERVED_PREFIXES
                    ):
                        errors.append(
                            f"{ctx}.additionalHeaders header {raw_name!r} is reserved by MCP."
                        )
                    elif custom_auth_header and lower_name == custom_auth_header:
                        errors.append(
                            f"{ctx}.additionalHeaders header {raw_name!r} conflicts with authentication.headerName."
                        )
                    elif lower_name in seen_header_names:
                        errors.append(
                            f"{ctx}.additionalHeaders duplicate header name {raw_name!r}."
                        )
                    else:
                        seen_header_names.add(lower_name)

                    if not is_valid_header_value(raw_value):
                        errors.append(
                            f"{ctx}.additionalHeaders[{raw_name!r}] has empty or unsafe header value."
                        )

        if "documentationURL" in server and server["documentationURL"] is not None:
            if not is_valid_doc_url(server["documentationURL"]):
                errors.append(
                    f"{ctx}.documentationURL must be a credential-free https:// URL, got {server['documentationURL']!r}."
                )

        if "credentialNote" in server and server["credentialNote"] is not None:
            if not isinstance(server["credentialNote"], str):
                errors.append(f"{ctx}.credentialNote must be a string.")

        if "aliases" in server and server["aliases"] is not None:
            aliases = server["aliases"]
            if not isinstance(aliases, list) or not all(
                is_non_empty_str(a) for a in aliases
            ):
                errors.append(f"{ctx}.aliases must be a list of non-empty strings.")

        if logo_map and isinstance(sid, str) and sid.strip():
            asset_name = logo_map.get(sid)
            if asset_name is None:
                errors.append(
                    f"{ctx} ({sid!r}): missing MCPServerLogoCatalog entry in Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/MCPServerCatalog.swift."
                )
            elif assets_dir is not None:
                asset_err = validate_imageset(assets_dir, asset_name)
                if asset_err is not None:
                    errors.append(f"{ctx} ({sid!r}): {asset_err}.")

        stats["servers"] += 1

    empty_categories = sorted(category_ids - used_categories)
    for cid in empty_categories:
        warnings.append(f"Category {cid!r} has no servers assigned.")

    if compare_path is not None:
        if not compare_path.is_file():
            errors.append(f"Comparison catalog file not found: {compare_path}")
        elif compare_path.read_bytes() != raw:
            errors.append(
                f"Catalog mismatch: {catalog_path} differs from {compare_path}."
            )

    return errors, warnings, stats


def main() -> int:
    repo_root = Path(__file__).resolve().parent.parent
    default_catalog = repo_root / "Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/Resources/MCPServerCatalog.json"

    parser = argparse.ArgumentParser(description="Validate BYOKchat MCPServerCatalog.json")
    parser.add_argument(
        "catalog",
        nargs="?",
        type=Path,
        default=default_catalog,
        help=f"Path to catalog JSON (default: {default_catalog})",
    )
    parser.add_argument(
        "--compare",
        type=Path,
        default=None,
        help="Optional second catalog JSON path to verify byte-for-byte parity",
    )
    parser.add_argument(
        "--skip-logo-check",
        action="store_true",
        help="Skip MCPServerLogoCatalog and Assets.xcassets logo asset verification",
    )
    args = parser.parse_args()

    errors, warnings, stats = validate_catalog(
        args.catalog,
        repo_root=repo_root,
        compare_path=args.compare,
        skip_logo_check=args.skip_logo_check,
    )

    for warning in warnings:
        print(f"WARN: {warning}")

    if errors:
        for err in errors:
            print(f"ERROR: {err}", file=sys.stderr)
        print(
            f"\nMCP server catalog validation failed with {len(errors)} error(s).",
            file=sys.stderr,
        )
        return 1

    print(
        f"OK: {args.catalog} (revision={stats['revision']}, categories={stats['categories']}, "
        f"servers={stats['servers']}, bytes={stats['bytes']})"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
