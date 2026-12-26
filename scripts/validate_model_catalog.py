#!/usr/bin/env python3
"""Validate BYOKchat's ModelCatalog.json against runtime schema & operational rules.

Zero third-party dependencies (Python 3 stdlib only) so agents and CI can run it
directly without building Swift packages.
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from datetime import date, datetime, timedelta, timezone
from decimal import Decimal, InvalidOperation
from pathlib import Path
from urllib.parse import urlparse

MAX_PAYLOAD_BYTES = 2 * 1024 * 1024
SUPPORTED_SCHEMA_VERSION = 1

KNOWN_PROVIDERS = {
    "openai",
    "xai",
    "meta",
    "deepseek",
    "zai",
    "moonshot",
    "minimax",
    "qwen",
    "mistral",
    "groq",
    "together",
    "fireworks",
    "openrouter",
    "vercel",
    "nvidia",
    "anthropic",
    "gemini",
}

VALID_CONTEXT_WINDOW_KINDS = {"combined", "inputOnly"}
VALID_REASONING_KINDS = {"unknown", "unsupported", "fixed", "efforts", "budget"}
VALID_EFFORTS = {"minimal", "low", "medium", "high", "xhigh", "max"}
VALID_RATE_FIELDS = ("input", "output", "cachedInput", "cacheWrite", "longCacheWrite")
VALID_MULTIPLIER_FIELDS = (
    "longContextInputMultiplier",
    "longContextOutputMultiplier",
    "peakMultiplier",
)

DAY_RE = re.compile(r"^\d{4}-\d{2}-\d{2}$")
ISO_UTC_RE = re.compile(r"^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$")
REVISION_RE = re.compile(r"^\d{10}$")


def parse_strict_day(value: object) -> date | None:
    if not isinstance(value, str) or not DAY_RE.match(value):
        return None
    try:
        parsed = datetime.strptime(value, "%Y-%m-%d").date()
    except ValueError:
        return None
    return parsed if parsed.isoformat() == value else None


def parse_decimal(value: object) -> Decimal | None:
    if not isinstance(value, str) or not value.strip():
        return None
    try:
        parsed = Decimal(value)
    except InvalidOperation:
        return None
    if not parsed.is_finite():
        return None
    return parsed


def is_pos_int(value: object) -> bool:
    return isinstance(value, int) and not isinstance(value, bool) and value > 0


def validate_catalog(
    catalog_path: Path,
    *,
    as_of: date,
    allow_expired: bool = False,
    warn_expiring_days: int = 30,
    compare_path: Path | None = None,
) -> tuple[list[str], list[str], dict[str, int]]:
    errors: list[str] = []
    warnings: list[str] = []
    stats = {
        "bytes": 0,
        "revision": 0,
        "providers": 0,
        "models": 0,
        "reasoningRules": 0,
        "pricingEntries": 0,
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

    providers = data.get("providers")
    if not isinstance(providers, dict) or not providers:
        errors.append("providers must be a non-empty object.")
        providers = {}

    stats["providers"] = len(providers)
    for provider_key, section in providers.items():
        if not isinstance(provider_key, str) or not provider_key:
            errors.append(f"Invalid empty provider key: {provider_key!r}.")
            continue
        if provider_key not in KNOWN_PROVIDERS:
            errors.append(f"Unknown provider key {provider_key!r} (not in built-in ProviderKind set).")
        if not isinstance(section, dict):
            errors.append(f"providers.{provider_key} must be an object.")
            continue

        models = section.get("models")
        if not isinstance(models, list):
            errors.append(f"providers.{provider_key}.models must be a list.")
            models = []

        seen_model_ids: set[str] = set()
        for idx, model in enumerate(models):
            ctx = f"providers.{provider_key}.models[{idx}]"
            if not isinstance(model, dict):
                errors.append(f"{ctx} must be an object.")
                continue
            mid = model.get("id")
            display_name = model.get("displayName")
            if not isinstance(mid, str) or not mid:
                errors.append(f"{ctx}.id must be a non-empty string.")
            elif mid in seen_model_ids:
                errors.append(f"{ctx}: duplicate model id {mid!r} under provider {provider_key!r}.")
            else:
                seen_model_ids.add(mid)
            if not isinstance(display_name, str) or not display_name:
                errors.append(f"{ctx}.displayName must be a non-empty string.")

            cw = model.get("contextWindow")
            if cw is not None and not is_pos_int(cw):
                errors.append(f"{ctx}.contextWindow must be a positive integer, got {cw!r}.")
            cw_kind = model.get("contextWindowKind")
            if cw_kind is not None and cw_kind not in VALID_CONTEXT_WINDOW_KINDS:
                errors.append(f"{ctx}.contextWindowKind invalid: {cw_kind!r}.")
            max_out = model.get("maxOutputTokens")
            if max_out is not None and not is_pos_int(max_out):
                errors.append(f"{ctx}.maxOutputTokens must be a positive integer, got {max_out!r}.")
            if is_pos_int(cw) and is_pos_int(max_out) and cw_kind == "combined" and max_out > cw:
                errors.append(
                    f"{ctx}: maxOutputTokens ({max_out}) exceeds combined contextWindow ({cw})."
                )

            for list_field in ("inputModalities", "outputModalities", "supportedParameters"):
                val = model.get(list_field)
                if not isinstance(val, list) or not all(
                    isinstance(item, str) and item for item in val
                ):
                    errors.append(f"{ctx}.{list_field} must be a list of non-empty strings.")
            if "releasedAt" in model and model["releasedAt"] is not None:
                if parse_strict_day(model["releasedAt"]) is None:
                    errors.append(
                        f"{ctx}.releasedAt must be a valid YYYY-MM-DD date, got {model['releasedAt']!r}."
                    )
            stats["models"] += 1

        rules = section.get("reasoningRules")
        if not isinstance(rules, list):
            errors.append(f"providers.{provider_key}.reasoningRules must be a list.")
            rules = []

        if provider_key == "nvidia" and rules:
            errors.append(
                "providers.nvidia.reasoningRules must be empty (ModelCapabilities ignores static reasoning rules for NVIDIA NIM)."
            )

        for idx, rule in enumerate(rules):
            ctx = f"providers.{provider_key}.reasoningRules[{idx}]"
            if not isinstance(rule, dict):
                errors.append(f"{ctx} must be an object.")
                continue
            match = rule.get("match")
            control = rule.get("control")
            if not isinstance(match, dict):
                errors.append(f"{ctx}.match must be an object.")
            else:
                present_keys = [
                    k for k in ("exactAny", "prefixAny", "containsAny") if k in match and match[k] is not None
                ]
                if not present_keys:
                    errors.append(f"{ctx}.match must specify at least one of exactAny/prefixAny/containsAny.")
                for k in present_keys:
                    vals = match[k]
                    if not isinstance(vals, list) or not vals or not all(
                        isinstance(v, str) and v for v in vals
                    ):
                        errors.append(f"{ctx}.match.{k} must be a non-empty list of non-empty strings.")
                        continue
                    for v in vals:
                        if v != v.lower() or "_" in v:
                            errors.append(
                                f"{ctx}.match.{k} entry {v!r} must be lowercase with hyphens (Swift normalizes IDs with lowercased() and '_' -> '-')."
                            )
                if provider_key == "openrouter":
                    if "prefixAny" in present_keys or "containsAny" in present_keys:
                        errors.append(
                            f"{ctx}.match: OpenRouter reasoningRules must not use prefixAny/containsAny; "
                            "routed models rely on live /models discovery metadata and reasoning-free probes."
                        )
                    for v in match.get("exactAny") or []:
                        if isinstance(v, str) and not v.startswith("openrouter/"):
                            errors.append(
                                f"{ctx}.match.exactAny entry {v!r}: OpenRouter reasoningRules may only target "
                                "'openrouter/*' meta-routers; routed upstream models rely on live /models discovery."
                            )

            if not isinstance(control, dict):
                errors.append(f"{ctx}.control must be an object.")
            else:
                kind = control.get("kind")
                if kind not in VALID_REASONING_KINDS:
                    errors.append(f"{ctx}.control.kind invalid: {kind!r}.")
                efforts = control.get("efforts")
                if efforts is not None:
                    if not isinstance(efforts, list) or not all(
                        e in VALID_EFFORTS for e in efforts
                    ):
                        errors.append(f"{ctx}.control.efforts contains invalid values: {efforts!r}.")
                default_effort = control.get("defaultEffort")
                if default_effort is not None:
                    if default_effort not in VALID_EFFORTS:
                        errors.append(f"{ctx}.control.defaultEffort invalid: {default_effort!r}.")
                    elif isinstance(efforts, list) and efforts and default_effort not in efforts:
                        errors.append(
                            f"{ctx}.control.defaultEffort {default_effort!r} is not in efforts {efforts!r}."
                        )
                budget = control.get("budget")
                if budget is not None:
                    if not isinstance(budget, dict):
                        errors.append(f"{ctx}.control.budget must be an object.")
                    else:
                        minimum = budget.get("minimum")
                        maximum = budget.get("maximum")
                        default_tokens = budget.get("defaultTokens")
                        allows_auto = budget.get("allowsAutomatic", False)
                        if not is_pos_int(minimum):
                            errors.append(f"{ctx}.control.budget.minimum must be > 0.")
                        if maximum is not None and (
                            not is_pos_int(maximum) or (is_pos_int(minimum) and maximum < minimum)
                        ):
                            errors.append(f"{ctx}.control.budget.maximum must be >= minimum.")
                        if not isinstance(default_tokens, int) or isinstance(default_tokens, bool):
                            errors.append(f"{ctx}.control.budget.defaultTokens must be an integer.")
                        elif default_tokens == -1:
                            if allows_auto is not True:
                                errors.append(
                                    f"{ctx}.control.budget.defaultTokens == -1 requires allowsAutomatic == true."
                                )
                        else:
                            if is_pos_int(minimum) and default_tokens < minimum:
                                errors.append(
                                    f"{ctx}.control.budget.defaultTokens ({default_tokens}) < minimum ({minimum})."
                                )
                            if is_pos_int(maximum) and default_tokens > maximum:
                                errors.append(
                                    f"{ctx}.control.budget.defaultTokens ({default_tokens}) > maximum ({maximum})."
                                )
            stats["reasoningRules"] += 1

    pricing = data.get("pricing")
    if not isinstance(pricing, dict):
        errors.append("pricing must be an object.")
        pricing = {}

    if pricing.get("currency") != "USD":
        errors.append(f"pricing.currency must be 'USD', got {pricing.get('currency')!r}.")
    if pricing.get("units") != "USD per 1000000 tokens":
        errors.append(
            f"pricing.units must be 'USD per 1000000 tokens', got {pricing.get('units')!r}."
        )

    entries = pricing.get("entries")
    if not isinstance(entries, list):
        errors.append("pricing.entries must be a list.")
        entries = []

    stats["pricingEntries"] = len(entries)
    seen_pricing_keys: set[str] = set()
    warn_cutoff = as_of + timedelta(days=warn_expiring_days)

    for idx, entry in enumerate(entries):
        ctx = f"pricing.entries[{idx}]"
        if not isinstance(entry, dict):
            errors.append(f"{ctx} must be an object.")
            continue
        prov = entry.get("provider")
        if not isinstance(prov, str) or not prov:
            errors.append(f"{ctx}.provider must be a non-empty string.")
        elif prov not in KNOWN_PROVIDERS:
            errors.append(f"{ctx}.provider {prov!r} is not in built-in ProviderKind set.")

        model_ids = entry.get("modelIDs")
        if not isinstance(model_ids, list) or not model_ids or not all(
            isinstance(m, str) and m for m in model_ids
        ):
            errors.append(f"{ctx}.modelIDs must be a non-empty list of non-empty strings.")
        elif isinstance(prov, str) and prov:
            for mid in model_ids:
                key = f"{prov}:{mid}"
                if key in seen_pricing_keys:
                    errors.append(f"{ctx}: duplicate pricing key {key!r}.")
                seen_pricing_keys.add(key)

        source_url = entry.get("sourceURL")
        parsed_url = urlparse(source_url) if isinstance(source_url, str) else None
        if not parsed_url or parsed_url.scheme != "https" or not parsed_url.netloc:
            errors.append(f"{ctx}.sourceURL must be a valid https:// URL, got {source_url!r}.")

        verified_at = entry.get("verifiedAt")
        if parse_strict_day(verified_at) is None:
            errors.append(f"{ctx}.verifiedAt must be a valid YYYY-MM-DD date, got {verified_at!r}.")

        if "validUntil" in entry and entry["validUntil"] is not None:
            valid_until = parse_strict_day(entry["validUntil"])
            if valid_until is None:
                errors.append(
                    f"{ctx}.validUntil must be a valid YYYY-MM-DD date, got {entry['validUntil']!r}."
                )
            elif valid_until <= as_of:
                msg = (
                    f"{ctx} ({prov}:{model_ids}) pricing expired on {valid_until.isoformat()} "
                    f"(as of {as_of.isoformat()})."
                )
                if allow_expired:
                    warnings.append(msg)
                else:
                    errors.append(msg)
            elif valid_until <= warn_cutoff:
                warnings.append(
                    f"{ctx} ({prov}:{model_ids}) pricing expires soon on {valid_until.isoformat()}."
                )

        rates = entry.get("rates")
        if not isinstance(rates, dict):
            errors.append(f"{ctx}.rates must be an object.")
        else:
            present_rates = [k for k in VALID_RATE_FIELDS if k in rates and rates[k] is not None]
            if not present_rates:
                errors.append(f"{ctx}.rates must specify at least one rate field.")
            for k in present_rates:
                dec = parse_decimal(rates[k])
                if dec is None or dec < 0:
                    errors.append(
                        f"{ctx}.rates.{k} must be a non-negative decimal string, got {rates[k]!r}."
                    )

        for mult_field in VALID_MULTIPLIER_FIELDS:
            if mult_field in entry and entry[mult_field] is not None:
                dec = parse_decimal(entry[mult_field])
                if dec is None or dec <= 0:
                    errors.append(
                        f"{ctx}.{mult_field} must be a decimal string > 0, got {entry[mult_field]!r}."
                    )

        if "longContextThreshold" in entry and entry["longContextThreshold"] is not None:
            if not is_pos_int(entry["longContextThreshold"]):
                errors.append(
                    f"{ctx}.longContextThreshold must be a positive integer, got {entry['longContextThreshold']!r}."
                )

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
    default_catalog = repo_root / "Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/Resources/ModelCatalog.json"

    parser = argparse.ArgumentParser(description="Validate BYOKchat ModelCatalog.json")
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
        "--as-of",
        type=str,
        default=None,
        help="UTC date (YYYY-MM-DD) used for validUntil expiry checks (default: today UTC)",
    )
    parser.add_argument(
        "--allow-expired",
        action="store_true",
        help="Treat expired validUntil entries as warnings instead of errors",
    )
    parser.add_argument(
        "--warn-expiring-days",
        type=int,
        default=30,
        help="Warn when validUntil is within N days (default: 30)",
    )
    args = parser.parse_args()

    if args.as_of is not None:
        as_of = parse_strict_day(args.as_of)
        if as_of is None:
            print(f"error: --as-of must be YYYY-MM-DD, got {args.as_of!r}", file=sys.stderr)
            return 2
    else:
        as_of = datetime.now(timezone.utc).date()

    errors, warnings, stats = validate_catalog(
        args.catalog,
        as_of=as_of,
        allow_expired=args.allow_expired,
        warn_expiring_days=args.warn_expiring_days,
        compare_path=args.compare,
    )

    for warning in warnings:
        print(f"WARN: {warning}")

    if errors:
        for err in errors:
            print(f"ERROR: {err}", file=sys.stderr)
        print(
            f"\nModel catalog validation failed with {len(errors)} error(s).",
            file=sys.stderr,
        )
        return 1

    print(
        f"OK: {args.catalog} (revision={stats['revision']}, providers={stats['providers']}, "
        f"models={stats['models']}, rules={stats['reasoningRules']}, "
        f"pricing={stats['pricingEntries']}, bytes={stats['bytes']})"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
