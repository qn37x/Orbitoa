#!/usr/bin/env python3
"""Static verifier for Orbitoa Swift 6 / SwiftUI / SwiftData workspace."""

from __future__ import annotations

import argparse
import json
import re
import sys
import xml.etree.ElementTree as ET
from dataclasses import dataclass
from pathlib import Path
from typing import Iterable

EXCLUDED_DIRS = {".git", ".build", ".swiftpm", "DerivedData", ".factory", "__pycache__"}
OPEN_TO_CLOSE = {"{": "}", "(": ")", "[": "]"}
CLOSE_TO_OPEN = {"}": "{", ")": "(", "]": "["}


@dataclass(frozen=True)
class Issue:
    severity: str  # "error" or "warning"
    file_path: str
    line: int
    message: str

    def to_dict(self) -> dict[str, object]:
        return {
            "severity": self.severity,
            "file": self.file_path,
            "line": self.line,
            "message": self.message,
        }


def _scan_swift(source: str, file_path: str) -> tuple[str, list[Issue]]:
    """Scan Swift source once, checking lexical balance and producing stripped source."""
    issues: list[Issue] = []
    out: list[str] = []

    # Stack of active contexts: "CODE", "STRING", "MULTILINE_STRING", "INTERP"
    ctx_stack: list[tuple[str, int]] = [("CODE", 1)]
    # Bracket stack: (char, line, is_interp_paren)
    bracket_stack: list[tuple[str, int, bool]] = []

    block_comment_depth = 0
    block_comment_start_line = 1
    in_line_comment = False

    n = len(source)
    i = 0
    line = 1

    while i < n:
        ch = source[i]
        nxt = source[i + 1] if i + 1 < n else ""

        if in_line_comment:
            if ch == "\n":
                in_line_comment = False
                out.append("\n")
                line += 1
            else:
                out.append(" ")
            i += 1
            continue

        if block_comment_depth > 0:
            if ch == "/" and nxt == "*":
                block_comment_depth += 1
                out.extend([" ", " "])
                i += 2
                continue
            if ch == "*" and nxt == "/":
                block_comment_depth -= 1
                out.extend([" ", " "])
                i += 2
                continue
            if ch == "\n":
                out.append("\n")
                line += 1
            else:
                out.append(" ")
            i += 1
            continue

        ctx, ctx_line = ctx_stack[-1]

        if ctx in ("CODE", "INTERP"):
            if ch == "/" and nxt == "/":
                in_line_comment = True
                out.extend([" ", " "])
                i += 2
                continue
            if ch == "/" and nxt == "*":
                block_comment_depth = 1
                block_comment_start_line = line
                out.extend([" ", " "])
                i += 2
                continue
            if ch == '"':
                if source[i : i + 3] == '"""':
                    ctx_stack.append(("MULTILINE_STRING", line))
                    out.extend([" ", " ", " "])
                    i += 3
                else:
                    ctx_stack.append(("STRING", line))
                    out.append(" ")
                    i += 1
                continue

            if ch in OPEN_TO_CLOSE:
                bracket_stack.append((ch, line, False))
                out.append(ch)
            elif ch in CLOSE_TO_OPEN:
                if not bracket_stack:
                    issues.append(
                        Issue(
                            severity="error",
                            file_path=file_path,
                            line=line,
                            message=f"Unexpected closing '{ch}'",
                        )
                    )
                else:
                    open_ch, open_line, is_interp = bracket_stack.pop()
                    expected = OPEN_TO_CLOSE[open_ch]
                    if ch != expected:
                        issues.append(
                            Issue(
                                severity="error",
                                file_path=file_path,
                                line=line,
                                message=(
                                    f"Mismatched closing '{ch}' "
                                    f"(expected '{expected}' for '{open_ch}' at line {open_line})"
                                ),
                            )
                        )
                    elif is_interp and ctx == "INTERP":
                        ctx_stack.pop()
                out.append(ch)
            else:
                out.append(ch)
                if ch == "\n":
                    line += 1
            i += 1
            continue

        if ctx == "STRING":
            if ch == "\n":
                issues.append(
                    Issue(
                        severity="error",
                        file_path=file_path,
                        line=ctx_line,
                        message="Unclosed string literal before newline",
                    )
                )
                ctx_stack.pop()
                out.append("\n")
                line += 1
                i += 1
                continue
            if ch == "\\":
                if nxt == "(":
                    ctx_stack.append(("INTERP", line))
                    bracket_stack.append(("(", line, True))
                    out.extend([" ", "("])
                    i += 2
                elif nxt != "":
                    if nxt == "\n":
                        out.extend([" ", "\n"])
                        line += 1
                    else:
                        out.extend([" ", " "])
                    i += 2
                else:
                    out.append(" ")
                    i += 1
                continue
            if ch == '"':
                ctx_stack.pop()
                out.append(" ")
                i += 1
                continue
            out.append(" ")
            i += 1
            continue

        if ctx == "MULTILINE_STRING":
            if ch == "\\":
                if nxt == "(":
                    ctx_stack.append(("INTERP", line))
                    bracket_stack.append(("(", line, True))
                    out.extend([" ", "("])
                    i += 2
                elif nxt != "":
                    if nxt == "\n":
                        out.extend([" ", "\n"])
                        line += 1
                    else:
                        out.extend([" ", " "])
                    i += 2
                else:
                    out.append(" ")
                    i += 1
                continue
            if source[i : i + 3] == '"""':
                ctx_stack.pop()
                out.extend([" ", " ", " "])
                i += 3
                continue
            if ch == "\n":
                out.append("\n")
                line += 1
            else:
                out.append(" ")
            i += 1
            continue

    if block_comment_depth > 0:
        issues.append(
            Issue(
                severity="error",
                file_path=file_path,
                line=block_comment_start_line,
                message="Unclosed block comment",
            )
        )

    while len(ctx_stack) > 1:
        ctx, ctx_line = ctx_stack.pop()
        if ctx == "MULTILINE_STRING":
            issues.append(
                Issue(
                    severity="error",
                    file_path=file_path,
                    line=ctx_line,
                    message="Unclosed multiline string literal",
                )
            )
        elif ctx == "STRING":
            issues.append(
                Issue(
                    severity="error",
                    file_path=file_path,
                    line=ctx_line,
                    message="Unclosed string literal",
                )
            )
        elif ctx == "INTERP":
            issues.append(
                Issue(
                    severity="error",
                    file_path=file_path,
                    line=ctx_line,
                    message="Unclosed string interpolation",
                )
            )

    for open_ch, open_line, is_interp in bracket_stack:
        if not is_interp:
            issues.append(
                Issue(
                    severity="error",
                    file_path=file_path,
                    line=open_line,
                    message=f"Unclosed '{open_ch}'",
                )
            )

    return "".join(out), issues


def strip_swift_comments_and_strings(source: str) -> str:
    """Return Swift source with comments and string contents replaced by spaces."""
    stripped, _ = _scan_swift(source, "<memory>")
    return stripped


def check_lexical_balance(source: str, file_path: str) -> list[Issue]:
    """Verify balanced {}, (), [] and closed comments/strings in Swift source."""
    _, issues = _scan_swift(source, file_path)
    return issues


def _brace_depths(stripped_source: str) -> list[int]:
    """Compute brace depth prior to each character index in stripped Swift source."""
    depths = [0] * len(stripped_source)
    depth = 0
    for idx, ch in enumerate(stripped_source):
        depths[idx] = depth
        if ch == "{":
            depth += 1
        elif ch == "}" and depth > 0:
            depth -= 1
    return depths


TOP_LEVEL_TYPE_RE = re.compile(
    r"(?:^|\n)[ \t]*(?:@\w+(?:\([^)]*\))?[ \t]+)*"
    r"(?:(?:public|internal|private|fileprivate|open|final|indirect|nonisolated)[ \t]+)*"
    r"\b(struct|class|enum|protocol|actor)\s+([A-Za-z_][A-Za-z0-9_]*)\b"
)


def extract_top_level_types(stripped_source: str) -> list[tuple[str, str, int]]:
    """Return list of (kind, name, line) for top-level type declarations."""
    depths = _brace_depths(stripped_source)
    results: list[tuple[str, str, int]] = []
    for match in TOP_LEVEL_TYPE_RE.finditer(stripped_source):
        kind_start = match.start(1)
        if kind_start < len(depths) and depths[kind_start] == 0:
            line = stripped_source[:kind_start].count("\n") + 1
            results.append((match.group(1), match.group(2), line))
    return results


SECRET_PATTERNS = [
    re.compile(r"\bsk_(?:live|test)_[A-Za-z0-9]{10,}"),
    re.compile(r"\bghp_[A-Za-z0-9]{20,}"),
    re.compile(r"\bAIza[0-9A-Za-z\-_]{20,}"),
    re.compile(r"\bAKIA[0-9A-Z]{16}\b"),
    re.compile(r"-----BEGIN (?:RSA |EC |OPENSSH )?PRIVATE KEY-----"),
    re.compile(r"""(?i)\b(?:api_?key|secret_?key|client_?secret)\s*[:=]\s*["'][A-Za-z0-9_\-]{12,}["']"""),
]

STRIPPED_FORBIDDEN_PATTERNS: list[tuple[re.Pattern[str], str]] = [
    (re.compile(r"\bUIScreen\.main\b"), "Forbidden UIScreen.main usage"),
    (re.compile(r"\btry!"), "Forbidden force-try (try!)"),
    (re.compile(r"\bas!"), "Forbidden force-cast (as!)"),
    (re.compile(r"URL\s*\(\s*string\s*:[^)]+\)\s*!(?![=])"), "Forbidden force-unwrap on URL(string:)"),
    (re.compile(r"\.first!(?![=])"), "Forbidden force-unwrap (.first!)"),
    (re.compile(r"\.last!(?![=])"), "Forbidden force-unwrap (.last!)"),
]


def check_forbidden_patterns(raw_source: str, stripped_source: str, file_path: str) -> list[Issue]:
    """Detect forbidden patterns in production Swift files."""
    issues: list[Issue] = []

    for line_no, raw_line in enumerate(raw_source.splitlines(), start=1):
        if re.search(r"\b(TODO|FIXME)\b", raw_line):
            issues.append(
                Issue("error", file_path, line_no, "Forbidden TODO/FIXME placeholder in production code")
            )
        if re.search(r'fatalError\s*\(\s*"Not implemented', raw_line):
            issues.append(
                Issue("error", file_path, line_no, 'Forbidden fatalError("Not implemented...") placeholder')
            )
        for secret_re in SECRET_PATTERNS:
            if secret_re.search(raw_line):
                issues.append(
                    Issue("error", file_path, line_no, "Potential hardcoded secret literal detected")
                )

    for pattern, message in STRIPPED_FORBIDDEN_PATTERNS:
        for match in pattern.finditer(stripped_source):
            line_no = stripped_source[: match.start()].count("\n") + 1
            issues.append(Issue("error", file_path, line_no, message))

    return issues


MODEL_ATTR_RE = re.compile(r"@Model\b")
AFTER_MODEL_DECL_RE = re.compile(
    r"^(?:\s*(?:@\w+(?:\([^)]*\))?|\b(?:public|internal|private|fileprivate|open|final|nonisolated)\b))*"
    r"\s*\b(struct|class|enum|protocol|actor)\b"
)
VIEW_STRUCT_RE = re.compile(
    r"\bstruct\s+([A-Za-z_][A-Za-z0-9_]*)\s*(?:<[^>{}]*>)?\s*:\s*[^{]*\bView\b[^{]*\{"
)
GLASS_OR_MATERIAL_RE = re.compile(
    r"\bglassEffect\b|\.(?:ultraThin|regular|thin|thick)Material\b|\bMaterial\b"
)


def _extract_brace_block(source: str, open_brace_index: int) -> str:
    """Return substring inside { ... } starting at open_brace_index."""
    depth = 0
    for idx in range(open_brace_index, len(source)):
        if source[idx] == "{":
            depth += 1
        elif source[idx] == "}":
            depth -= 1
            if depth == 0:
                return source[open_brace_index : idx + 1]
    return source[open_brace_index:]


def check_swiftui_swiftdata(stripped_source: str, file_path: str) -> list[Issue]:
    """Verify SwiftUI View body, SwiftData @Model class usage, and Reduce Transparency checks."""
    issues: list[Issue] = []

    for match in MODEL_ATTR_RE.finditer(stripped_source):
        tail = stripped_source[match.end() :]
        decl_match = AFTER_MODEL_DECL_RE.match(tail)
        line_no = stripped_source[: match.start()].count("\n") + 1
        if not decl_match or decl_match.group(1) != "class":
            issues.append(
                Issue(
                    "error",
                    file_path,
                    line_no,
                    "@Model must annotate a class (never a struct or other type)",
                )
            )

    for match in VIEW_STRUCT_RE.finditer(stripped_source):
        struct_name = match.group(1)
        open_idx = match.end() - 1
        block = _extract_brace_block(stripped_source, open_idx)
        if not re.search(r"\bvar\s+body\s*:\s*some\s+View\b", block):
            line_no = stripped_source[: match.start()].count("\n") + 1
            issues.append(
                Issue(
                    "error",
                    file_path,
                    line_no,
                    f"SwiftUI View struct '{struct_name}' must declare 'var body: some View'",
                )
            )

    glass_match = GLASS_OR_MATERIAL_RE.search(stripped_source)
    if glass_match and "accessibilityReduceTransparency" not in stripped_source:
        line_no = stripped_source[: glass_match.start()].count("\n") + 1
        issues.append(
            Issue(
                "error",
                file_path,
                line_no,
                "Files using glassEffect or Material must check accessibilityReduceTransparency",
            )
        )

    return issues


ACTOR_DECL_RE = re.compile(
    r"(?:^|[\n;{])[ \t]*(?:@\w+(?:\([^)]*\))?\s+|"
    r"\b(?:public|internal|private|fileprivate|open|package|final|distributed)\b\s+)*"
    r"\bactor\s+([A-Za-z_][A-Za-z0-9_]*)\b"
)
MAIN_ACTOR_TYPE_RE = re.compile(
    r"@MainActor\b"
    r"(?:\s*(?:@\w+(?:\([^)]*\))?|\b(?:public|internal|private|fileprivate|open|package|final|indirect|nonisolated)\b))*"
    r"\s*\b(?:class|struct|enum)\s+([A-Za-z_][A-Za-z0-9_]*)\b"
)
SIGNATURE_START_RE = re.compile(
    r"(?:(?<![.`])\binit[?!]?|\bfunc\s+(?:[A-Za-z_][A-Za-z0-9_]*|[+\-*/%&|^~<>!=?.]+))(?:\s*<[^;{}()]*>)?\s*\("
)
DEFAULT_ARG_INIT_RE = re.compile(
    r"(?<![=!<>])=(?!=)\s*([A-Za-z_][A-Za-z0-9_]*)\s*\("
)


def extract_isolated_type_names(stripped_source: str) -> set[str]:
    """Return actor and @MainActor class/struct/enum names declared in stripped Swift source."""
    names = set(ACTOR_DECL_RE.findall(stripped_source))
    names.update(MAIN_ACTOR_TYPE_RE.findall(stripped_source))
    return names


def _find_matching_paren(source: str, open_paren_index: int) -> int:
    """Return exclusive end index of balanced (...) starting at open_paren_index."""
    depth = 0
    for idx in range(open_paren_index, len(source)):
        if source[idx] == "(":
            depth += 1
        elif source[idx] == ")":
            depth -= 1
            if depth == 0:
                return idx + 1
    return len(source)


def check_isolated_default_arg_inits(
    stripped_source: str,
    isolated_types: set[str],
    file_path: str,
) -> list[Issue]:
    """Flag init/func default parameter expressions that directly instantiate isolated types."""
    if not isolated_types:
        return []

    issues: list[Issue] = []
    pos = 0
    n = len(stripped_source)
    while pos < n:
        match = SIGNATURE_START_RE.search(stripped_source, pos)
        if not match:
            break
        open_idx = match.end() - 1
        end_idx = _find_matching_paren(stripped_source, open_idx)
        param_list = stripped_source[open_idx:end_idx]
        for default_match in DEFAULT_ARG_INIT_RE.finditer(param_list):
            type_name = default_match.group(1)
            if type_name in isolated_types:
                line_no = stripped_source[: open_idx + default_match.start(1)].count("\n") + 1
                issues.append(
                    Issue(
                        "error",
                        file_path,
                        line_no,
                        f"Isolated type '{type_name}' instantiated in default parameter; "
                        f"use '{type_name}? = nil' and assign inside the body",
                    )
                )
        pos = end_idx
    return issues


MODEL_CONFIG_CALL_RE = re.compile(r"\bModelConfiguration\s*\(")
UNSAFE_GROUP_CONTAINER_RE = re.compile(
    r"\bgroupContainer\s*:\s*\.(?:identifier\b|automatic\b)"
)
CLOUDKIT_NONE_RE = re.compile(r"\bcloudKitDatabase\s*:\s*\.none\b")
URL_ARG_RE = re.compile(r"\burl\s*:")
GROUP_CONTAINER_NONE_RE = re.compile(r"\bgroupContainer\s*:\s*\.none\b")


def check_swiftdata_entitlement_safety(stripped_source: str, file_path: str) -> list[Issue]:
    """Verify ModelConfiguration calls do not rely on implicit App Group or CloudKit entitlements."""
    issues: list[Issue] = []
    pos = 0
    n = len(stripped_source)
    while pos < n:
        match = MODEL_CONFIG_CALL_RE.search(stripped_source, pos)
        if not match:
            break
        open_idx = match.end() - 1
        end_idx = _find_matching_paren(stripped_source, open_idx)
        args_text = stripped_source[open_idx:end_idx]
        line_no = stripped_source[: match.start()].count("\n") + 1

        flagged_group = bool(UNSAFE_GROUP_CONTAINER_RE.search(args_text))
        if flagged_group:
            issues.append(
                Issue(
                    "error",
                    file_path,
                    line_no,
                    "ModelConfiguration must not use groupContainer .identifier or .automatic; "
                    "resolve containerURL and pass url: or groupContainer: .none",
                )
            )

        if not CLOUDKIT_NONE_RE.search(args_text):
            issues.append(
                Issue(
                    "error",
                    file_path,
                    line_no,
                    "ModelConfiguration must explicitly set cloudKitDatabase: .none to avoid entitlement crashes",
                )
            )

        if (
            not flagged_group
            and not URL_ARG_RE.search(args_text)
            and not GROUP_CONTAINER_NONE_RE.search(args_text)
        ):
            issues.append(
                Issue(
                    "error",
                    file_path,
                    line_no,
                    "Non-URL ModelConfiguration must explicitly set groupContainer: .none",
                )
            )

        pos = end_idx
    return issues


def _extract_project_yml_sources(project_yml_text: str) -> list[str]:
    """Parse `sources:` `- path: ...` entries from project.yml."""
    paths: list[str] = []
    in_sources = False
    sources_indent = -1

    for raw_line in project_yml_text.splitlines():
        if not raw_line.strip() or raw_line.lstrip().startswith("#"):
            continue
        indent = len(raw_line) - len(raw_line.lstrip(" "))
        stripped = raw_line.strip()

        if re.match(r"^sources\s*:", stripped):
            in_sources = True
            sources_indent = indent
            continue

        if in_sources:
            if indent <= sources_indent and not stripped.startswith("-"):
                in_sources = False
                continue
            path_match = re.match(r"^(?:-\s*)?path\s*:\s*(.+)$", stripped)
            if path_match:
                val = path_match.group(1).strip().strip('"').strip("'")
                if val:
                    paths.append(val)

    return paths


def _iter_files_by_suffix(root: Path, suffixes: tuple[str, ...]) -> Iterable[Path]:
    resolved_root = root.resolve()
    for path in sorted(resolved_root.rglob("*")):
        rel_parts = path.relative_to(resolved_root).parts
        if any(part in EXCLUDED_DIRS for part in rel_parts):
            continue
        if path.is_file() and path.suffix in suffixes:
            yield path


def check_config_and_xml(root: Path) -> list[Issue]:
    """Verify required config files exist, are non-empty, XML plists parse, and project.yml paths exist."""
    issues: list[Issue] = []

    required_files = [
        "project.yml",
        ".swiftlint.yml",
        ".github/workflows/ios-ci.yml",
        "Package.swift",
        "OrbitoaApp/App/Info.plist",
        "OrbitoaApp/App/OrbitoaApp.entitlements",
    ]
    for rel in required_files:
        target = root / rel
        if not target.is_file() or target.stat().st_size == 0:
            issues.append(
                Issue("error", rel, 1, f"Required config file '{rel}' is missing or empty")
            )

    project_yml = root / "project.yml"
    if project_yml.is_file():
        yml_text = project_yml.read_text(encoding="utf-8")
        for src_path in _extract_project_yml_sources(yml_text):
            if not (root / src_path).exists():
                issues.append(
                    Issue(
                        "error",
                        "project.yml",
                        1,
                        f"Source path '{src_path}' listed in project.yml does not exist",
                    )
                )

    for xml_file in _iter_files_by_suffix(root, (".plist", ".entitlements")):
        rel_path = str(xml_file.relative_to(root))
        try:
            ET.parse(xml_file)
        except ET.ParseError as exc:
            issues.append(
                Issue("error", rel_path, 1, f"Invalid XML in {rel_path}: {exc}")
            )

    return issues


def check_feature_test_parity(root: Path) -> list[Issue]:
    """Ensure each OrbitoaApp/Features/<Name> directory has matching XCTest assertions under OrbitoaAppTests."""
    issues: list[Issue] = []
    features_dir = root / "OrbitoaApp" / "Features"
    if not features_dir.is_dir():
        return issues

    tests_dir = root / "OrbitoaAppTests"
    test_files = list(_iter_files_by_suffix(tests_dir, (".swift",))) if tests_dir.is_dir() else []

    for feature_dir in sorted(p for p in features_dir.iterdir() if p.is_dir()):
        feature_name = feature_dir.name
        needle = feature_name.lower()
        has_matching_test = False
        for test_file in test_files:
            rel_lower = str(test_file.relative_to(tests_dir)).lower()
            if needle in rel_lower:
                content = test_file.read_text(encoding="utf-8")
                if re.search(r"\bXCTAssert\w*\b|#expect\b", content):
                    has_matching_test = True
                    break
        if not has_matching_test:
            issues.append(
                Issue(
                    "error",
                    f"OrbitoaApp/Features/{feature_name}",
                    1,
                    f"Feature '{feature_name}' lacks matching test file with XCTAssert or #expect under OrbitoaAppTests/",
                )
            )

    return issues



LEGACY_BRAND_RE = re.compile(r"yolloa", re.IGNORECASE)


def check_legacy_brand_names(root: Path) -> list[Issue]:
    """Reject legacy Yolloa brand references in canonical Orbitoa sources and configs."""
    issues: list[Issue] = []
    config_files = [
        "project.yml",
        "Package.swift",
        ".swiftlint.yml",
        ".github/workflows/ios-ci.yml",
        ".github/workflows/build-unsigned-ipa.yml",
    ]
    candidates: list[Path] = [root / rel for rel in config_files if (root / rel).is_file()]
    for folder in ("OrbitoaApp", "OrbitoaWidgets", "OrbitoaAppTests"):
        target_dir = root / folder
        if target_dir.is_dir():
            candidates.extend(
                _iter_files_by_suffix(target_dir, (".swift", ".plist", ".entitlements"))
            )

    for candidate in candidates:
        rel = str(candidate.relative_to(root))
        if LEGACY_BRAND_RE.search(rel):
            issues.append(
                Issue("error", rel, 1, f"Legacy brand name found in path '{rel}'; use 'Orbitoa'")
            )
        content = candidate.read_text(encoding="utf-8")
        for line_no, line in enumerate(content.splitlines(), start=1):
            if LEGACY_BRAND_RE.search(line):
                issues.append(
                    Issue(
                        "error",
                        rel,
                        line_no,
                        "Legacy brand reference 'Yolloa' found; canonical name is 'Orbitoa'",
                    )
                )
                break
    return issues


def _target_name_for_path(rel_path: str) -> str | None:
    parts = Path(rel_path).parts
    if not parts:
        return None
    if parts[0] in ("OrbitoaApp", "OrbitoaWidgets", "OrbitoaAppTests"):
        return parts[0]
    return None


def _is_production_path(rel_path: str) -> bool:
    parts = Path(rel_path).parts
    return bool(parts and parts[0] in ("OrbitoaApp", "OrbitoaWidgets"))


def _resolve_swift_files(root: Path, files: list[Path] | None) -> list[Path]:
    if files is None:
        return list(_iter_files_by_suffix(root, (".swift",)))
    resolved: list[Path] = []
    for item in files:
        candidate = item if item.is_absolute() else (root / item)
        if candidate.is_file() and candidate.suffix == ".swift":
            resolved.append(candidate.resolve())
    return resolved


DECISION_PATTERN = re.compile(
    r"==|!=|<=|>=|&&|\|\||(?<!-)>(?![>=])|<(?![<=])|\bguard\b|\bswitch\b"
)
ASSERTION_PATTERN = re.compile(r"\bXCTAssert\w*\b|#expect\b")


def audit_branches(root: Path, files: list[Path] | None = None) -> dict[str, object]:
    """Count decision points in Swift source vs assertions in tests."""
    swift_files = _resolve_swift_files(root, files)
    decision_points = 0
    assertions = 0
    per_file: list[dict[str, object]] = []

    for swift_file in swift_files:
        try:
            rel_path = str(swift_file.resolve().relative_to(root.resolve()))
        except ValueError:
            rel_path = str(swift_file)
        raw = swift_file.read_text(encoding="utf-8")
        stripped = strip_swift_comments_and_strings(raw)
        is_test = "OrbitoaAppTests" in Path(rel_path).parts or swift_file.name.endswith("Tests.swift")
        if is_test:
            count = len(ASSERTION_PATTERN.findall(stripped))
            assertions += count
            per_file.append({"file": rel_path, "kind": "test", "assertions": count})
        else:
            count = len(DECISION_PATTERN.findall(stripped))
            decision_points += count
            per_file.append({"file": rel_path, "kind": "source", "decision_points": count})

    ratio = round(assertions / decision_points, 3) if decision_points > 0 else 1.0
    return {
        "decision_points": decision_points,
        "assertions": assertions,
        "assertion_to_decision_ratio": ratio,
        "files": per_file,
    }


def verify_project(
    root: Path,
    files: list[Path] | None = None,
    strict: bool = False,
) -> tuple[bool, list[Issue]]:
    """Run all static verification checks and return (ok, issues)."""
    root = root.resolve()
    issues: list[Issue] = []

    if files is None:
        issues.extend(check_config_and_xml(root))
        issues.extend(check_feature_test_parity(root))
        issues.extend(check_legacy_brand_names(root))

    swift_files = _resolve_swift_files(root, files)
    context_files = list(dict.fromkeys([*_iter_files_by_suffix(root, (".swift",)), *swift_files]))
    scanned: dict[Path, tuple[str, str, str, list[Issue]]] = {}
    isolated_types: set[str] = set()

    for swift_file in context_files:
        try:
            rel_path = str(swift_file.resolve().relative_to(root))
        except ValueError:
            rel_path = str(swift_file)
        raw = swift_file.read_text(encoding="utf-8")
        stripped, lex_issues = _scan_swift(raw, rel_path)
        scanned[swift_file] = (rel_path, raw, stripped, lex_issues)
        isolated_types.update(extract_isolated_type_names(stripped))

    seen_types: dict[tuple[str, str], tuple[str, int]] = {}

    for swift_file in swift_files:
        rel_path, raw, stripped, lex_issues = scanned[swift_file]
        issues.extend(lex_issues)

        target = _target_name_for_path(rel_path)
        if target in ("OrbitoaApp", "OrbitoaWidgets"):
            for _, type_name, line_no in extract_top_level_types(stripped):
                key = (target, type_name)
                if key in seen_types:
                    first_file, first_line = seen_types[key]
                    issues.append(
                        Issue(
                            "error",
                            rel_path,
                            line_no,
                            f"Duplicate top-level type '{type_name}' in target '{target}' "
                            f"(previously declared at {first_file}:{first_line})",
                        )
                    )
                else:
                    seen_types[key] = (rel_path, line_no)

        if _is_production_path(rel_path):
            issues.extend(check_forbidden_patterns(raw, stripped, rel_path))
            issues.extend(check_swiftui_swiftdata(stripped, rel_path))
            issues.extend(check_swiftdata_entitlement_safety(stripped, rel_path))

        issues.extend(check_isolated_default_arg_inits(stripped, isolated_types, rel_path))

    if strict:
        ok = len(issues) == 0
    else:
        ok = not any(issue.severity == "error" for issue in issues)
    return ok, issues


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Static verifier for Orbitoa Swift project")
    parser.add_argument("--root", default=".", help="Repository root directory")
    parser.add_argument("--strict", action="store_true", help="Treat warnings as errors")
    parser.add_argument("--files", nargs="*", help="Optional list of Swift files to verify")
    parser.add_argument(
        "--audit-branches",
        action="store_true",
        help="Report branch decision points vs test assertions",
    )
    parser.add_argument("--json", action="store_true", help="Output JSON report")
    args = parser.parse_args(argv)

    root = Path(args.root).resolve()
    file_paths = [Path(p) for p in args.files] if args.files else None

    ok, issues = verify_project(root=root, files=file_paths, strict=args.strict)
    audit = audit_branches(root=root, files=file_paths) if args.audit_branches else None

    if args.json:
        payload: dict[str, object] = {
            "ok": ok,
            "issue_count": len(issues),
            "issues": [issue.to_dict() for issue in issues],
        }
        if audit is not None:
            payload["audit"] = audit
        print(json.dumps(payload, indent=2))
    else:
        for issue in issues:
            print(f"[{issue.severity.upper()}] {issue.file_path}:{issue.line}: {issue.message}")
        if audit is not None:
            print(
                f"Branch audit: {audit['decision_points']} decision points, "
                f"{audit['assertions']} assertions (ratio={audit['assertion_to_decision_ratio']})"
            )
        if ok:
            print("verify_swift: OK (0 issues)")

    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
