#!/usr/bin/env python3
import fnmatch
import json
import os
import re
import sys

REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))


def _pre_decision(is_agy: bool, decision: str, reason: str) -> dict:
    if is_agy:
        return {"decision": decision, "reason": reason}
    return {
        "hookSpecificOutput": {
            "hookEventName": "PreToolUse",
            "permissionDecision": decision,
            "permissionDecisionReason": reason,
        }
    }


def _post_notice(is_agy: bool, path: str, notice: str) -> dict:
    if is_agy:
        return {"overwriteResult": f"Updated {path}. {notice}"}
    return {
        "hookSpecificOutput": {
            "hookEventName": "PostToolUse",
            "additionalContext": notice,
        }
    }


def _state_file(payload: dict) -> str:
    conv_id = re.sub(r"[^A-Za-z0-9_.-]", "_", payload.get("conversationId") or "default")
    art_dir = payload.get("artifactDirectoryPath") or ""
    if art_dir:
        scratch = os.path.join(art_dir, "scratch")
        os.makedirs(scratch, exist_ok=True)
        return os.path.join(scratch, f".scoped_rules_{conv_id}.json")
    return f"/tmp/moodiary_scoped_rules_{conv_id}.json"


def _matching_rules_for_path(raw_path: str) -> list[str]:
    if not raw_path:
        return []
    abs_path = os.path.abspath(raw_path) if os.path.isabs(raw_path) else os.path.abspath(os.path.join(REPO_ROOT, raw_path))
    try:
        rel = os.path.relpath(abs_path, REPO_ROOT).replace("\\", "/")
    except ValueError:
        return []
    if rel.startswith(".."):
        return []

    matched: list[str] = []

    # 1. Nested AGENTS.md walk along ancestor directories (excluding repo root AGENTS.md).
    parts = rel.split("/")[:-1]
    cur = ""
    for seg in parts:
        cur = f"{cur}/{seg}" if cur else seg
        candidate = f"{cur}/AGENTS.md"
        if candidate != rel and os.path.isfile(os.path.join(REPO_ROOT, candidate)):
            matched.append(candidate)

    # 2. Cross-directory path-scoped rules.
    is_ui_dart = rel.endswith(".dart") and (
        rel.startswith(("mobile/", "desktop/"))
        or "/presentation/" in f"/{rel}"
        or (rel.startswith("packages/") and "/test/" in f"/{rel}" and rel.endswith("_test.dart"))
        or rel.startswith((
            "packages/feature_base/moodiary_components/",
            "packages/feature_base/moodiary_editor/",
            "packages/core/moodiary_theme/",
            "packages/foundation/mui/",
        ))
    )
    if is_ui_dart and os.path.isfile(os.path.join(REPO_ROOT, ".agents/rules/mui-usage.md")):
        matched.append(".agents/rules/mui-usage.md")

    if "/pigeons/" in f"/{rel}" and os.path.isfile(os.path.join(REPO_ROOT, "packages/core/moodiary_native/AGENTS.md")):
        matched.append("packages/core/moodiary_native/AGENTS.md")

    if (
        "/hook/" in f"/{rel}"
        or rel.startswith(("mobile/ios/", ".github/workflows/"))
    ) and os.path.isfile(os.path.join(REPO_ROOT, "packages/foundation/AGENTS.md")):
        matched.append("packages/foundation/AGENTS.md")

    if rel.startswith((
        "packages/feature_base/moodiary_agent/",
        "packages/feature_base/moodiary_tools/",
        "packages/feature/moodiary_mcp/",
    )) and os.path.isfile(os.path.join(REPO_ROOT, "packages/feature/moodiary_assistant/AGENTS.md")):
        matched.append("packages/feature/moodiary_assistant/AGENTS.md")

    # Deduplicate preserving order.
    seen: set[str] = set()
    out: list[str] = []
    for item in matched:
        if item not in seen:
            seen.add(item)
            out.append(item)
    return out


def _queue_agy_scoped_rules(payload: dict, path: str) -> None:
    rules = _matching_rules_for_path(path)
    if not rules:
        return
    sf = _state_file(payload)
    state = {"loaded": [], "pending": []}
    if os.path.isfile(sf):
        try:
            state = json.load(open(sf, encoding="utf-8"))
        except Exception:
            state = {"loaded": [], "pending": []}
    loaded = set(state.get("loaded") or [])
    pending = list(state.get("pending") or [])
    changed = False
    for r in rules:
        if r not in loaded and r not in pending:
            pending.append(r)
            changed = True
    if changed:
        state["pending"] = pending
        with open(sf, "w", encoding="utf-8") as f:
            json.dump(state, f)


def _flush_agy_scoped_rules(payload: dict) -> dict:
    sf = _state_file(payload)
    if not os.path.isfile(sf):
        return {}
    try:
        state = json.load(open(sf, encoding="utf-8"))
    except Exception:
        return {}
    pending = list(state.get("pending") or [])
    if not pending:
        return {}
    loaded = list(state.get("loaded") or [])
    blocks: list[str] = []
    for r in pending:
        full = os.path.join(REPO_ROOT, r)
        if os.path.isfile(full):
            body = open(full, encoding="utf-8").read().strip()
            # Strip optional YAML frontmatter when injecting inline.
            body = re.sub(r"^---\s*\n.*?\n---\s*\n*", "", body, count=1, flags=re.S)
            blocks.append(f"<SCOPED_RULE path=\"{r}\">\n{body}\n</SCOPED_RULE>")
        if r not in loaded:
            loaded.append(r)
    state["loaded"] = loaded
    state["pending"] = []
    with open(sf, "w", encoding="utf-8") as f:
        json.dump(state, f)
    if not blocks:
        return {}
    return {
        "injectSteps": [
            {
                "systemMessage": {
                    "systemMessage": "Path-scoped repository rules loaded for accessed files:\n\n" + "\n\n".join(blocks)
                }
            }
        ],
        "terminationBehavior": "",
    }


def main() -> None:
    try:
        payload = json.load(sys.stdin)
    except Exception:
        print("{}")
        return

    event = payload.get("hookEventName") or payload.get("hook_event_name") or ""
    if event == "PreInvocation":
        print(json.dumps(_flush_agy_scoped_rules(payload)))
        return

    is_agy = "toolCall" in payload
    if is_agy:
        tc = payload.get("toolCall") or {}
        tool = tc.get("name") or ""
        args = tc.get("args") or {}
        cmd = args.get("CommandLine") or ""
        path = (args.get("Path") or "").replace("\\", "/")
        has_error = bool(payload.get("error"))
    else:
        tool = payload.get("tool_name") or ""
        args = payload.get("tool_input") or {}
        cmd = args.get("command") or ""
        path = (args.get("file_path") or "").replace("\\", "/")
        has_error = False

    if event == "PreToolUse":
        if tool in ("run_command", "Bash") and re.search(r"\bgh\s+pr\s+merge\b", cmd):
            has_squash = "--squash" in cmd
            has_empty_or_skip_body = bool(
                re.search(r"""--body(?:=|\s+)(?:""|''|"Changelog:\s*skip"|'Changelog:\s*skip')""", cmd)
            )
            if not (has_squash and has_empty_or_skip_body):
                print(json.dumps(_pre_decision(
                    is_agy,
                    "deny",
                    'Moodiary squash-merge rule: use `gh pr merge <N> --squash --subject "<title> (#<N>)" --body ""` (or `--body "Changelog: skip"`).',
                )))
                return

        if tool in ("edit_file", "write_file", "Edit", "MultiEdit", "Write"):
            if path.endswith("mobile/lib/app/lifecycle/app_lock_observer.dart"):
                print(json.dumps(_pre_decision(
                    is_agy,
                    "ask",
                    "Dated trap (2026-11-17, PR #398 closed): Do not fix AppLockObserver's currentConfiguration.uri.path skip check alone—reading the topmost route opens a real lock-on-leave bypass.",
                )))
                return

            if path.endswith("mobile/ios/Runner/Info.plist"):
                print(json.dumps(_pre_decision(
                    is_agy,
                    "ask",
                    "App Store constraint (2026-11-02): ITSAppUsesNonExemptEncryption stays false only while France is excluded and no proprietary cryptography is added.",
                )))
                return

    elif event == "PostToolUse" and not has_error and path:
        if is_agy and tool in ("read_file", "edit_file", "write_file"):
            _queue_agy_scoped_rules(payload, path)

        if tool in ("edit_file", "write_file", "Edit", "MultiEdit", "Write"):
            notice = None
            if "/pigeons/" in path and path.endswith(".dart"):
                notice = "Codegen reminder: run `fvm dart tool/task.dart pigeon` and commit generated bindings."
            elif path.endswith(".i18n.yaml"):
                notice = "Codegen reminder: run `fvm dart tool/task.dart i18n` and commit generated slang strings."
            elif "/rust/src/api/" in path and path.endswith(".rs"):
                notice = "Codegen reminder: run `fvm dart tool/task.dart gen-rust` and commit both Rust and Dart bindings."
            elif path.endswith(".drift"):
                notice = "Codegen reminder: run `fvm dart tool/task.dart build-runner` (and `drift_dev make-migrations` in moodiary_data if schemaVersion changed)."
            if notice:
                print(json.dumps(_post_notice(is_agy, path, notice)))
                return

    print("{}")


if __name__ == "__main__":
    main()
