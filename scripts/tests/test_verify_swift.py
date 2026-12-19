import dataclasses
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

SCRIPTS_DIR = Path(__file__).resolve().parent.parent
if str(SCRIPTS_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPTS_DIR))

import verify_swift  # noqa: E402


VALID_PLIST = """<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>
    <string>Orbitoa</string>
</dict>
</plist>
"""


def create_minimal_valid_repo(root: Path) -> None:
    (root / ".swiftlint.yml").write_text("line_length: 130\n", encoding="utf-8")
    (root / "Package.swift").write_text("// swift-tools-version: 6.0\n", encoding="utf-8")
    (root / "project.yml").write_text(
        "name: Orbitoa\ntargets:\n  OrbitoaApp:\n    sources:\n      - path: OrbitoaApp\n  OrbitoaAppTests:\n    sources:\n      - path: OrbitoaAppTests\n",
        encoding="utf-8",
    )
    workflows = root / ".github" / "workflows"
    workflows.mkdir(parents=True, exist_ok=True)
    (workflows / "ios-ci.yml").write_text("name: iOS CI\n", encoding="utf-8")

    app_dir = root / "OrbitoaApp" / "App"
    app_dir.mkdir(parents=True, exist_ok=True)
    (app_dir / "Info.plist").write_text(VALID_PLIST, encoding="utf-8")
    (app_dir / "OrbitoaApp.entitlements").write_text(VALID_PLIST, encoding="utf-8")
    (app_dir / "OrbitoaApp.swift").write_text(
        "import SwiftUI\n@main\nstruct OrbitoaApp: App {\n    var body: some Scene {\n        WindowGroup { Text(\"Hi\") }\n    }\n}\n",
        encoding="utf-8",
    )

    tests_dir = root / "OrbitoaAppTests"
    tests_dir.mkdir(parents=True, exist_ok=True)
    (tests_dir / "AppTests.swift").write_text(
        "import XCTest\nfinal class AppTests: XCTestCase {\n    func testOk() { XCTAssertTrue(true) }\n}\n",
        encoding="utf-8",
    )


class LexicalBalanceTests(unittest.TestCase):
    def test_balanced_swift_with_comments_strings_and_interpolation(self) -> None:
        src = '''
        // unmatched { [ ( in single line comment
        /* outer /* nested { [ ( */ still comment ) */
        let text = "hello \\"world\\" and { [ ("
        let interp = "value: \\(compute(a: [1, 2], b: { return 3 }))"
        let multi = """
        unmatched { ( [
        with \\(items.count) items
        """
        struct Demo {
            func run() -> [Int] { return [1, 2] }
        }
        '''
        issues = verify_swift.check_lexical_balance(src, "Demo.swift")
        self.assertEqual(issues, [])

    def test_unclosed_brace_detected(self) -> None:
        src = "struct Broken {\n    let x = 1\n"
        issues = verify_swift.check_lexical_balance(src, "Broken.swift")
        self.assertTrue(any("Unclosed" in i.message for i in issues))

    def test_mismatched_closing_bracket_detected(self) -> None:
        src = "let arr = [1, 2)\n"
        issues = verify_swift.check_lexical_balance(src, "Mismatch.swift")
        self.assertTrue(any("Mismatched" in i.message for i in issues))

    def test_unexpected_closing_brace_detected(self) -> None:
        src = "let x = 1\n}\n"
        issues = verify_swift.check_lexical_balance(src, "Extra.swift")
        self.assertTrue(any("Unexpected" in i.message for i in issues))

    def test_unclosed_block_comment_detected(self) -> None:
        src = "/* outer /* inner */ still open\nlet x = 1\n"
        issues = verify_swift.check_lexical_balance(src, "Comment.swift")
        self.assertTrue(any("block comment" in i.message.lower() for i in issues))

    def test_unclosed_string_literal_detected(self) -> None:
        src = 'let s = "unterminated\n'
        issues = verify_swift.check_lexical_balance(src, "Str.swift")
        self.assertTrue(any("string" in i.message.lower() for i in issues))

    def test_unclosed_multiline_string_detected(self) -> None:
        src = 'let s = """hello\nworld\n'
        issues = verify_swift.check_lexical_balance(src, "Multi.swift")
        self.assertTrue(any("multiline" in i.message.lower() or "string" in i.message.lower() for i in issues))

    def test_unclosed_interpolation_detected(self) -> None:
        src = 'let s = "hello \\(name"\n'
        issues = verify_swift.check_lexical_balance(src, "Interp.swift")
        self.assertTrue(len(issues) > 0)

    def test_issue_is_frozen_and_serializes_to_dict(self) -> None:
        issue = verify_swift.Issue(
            severity="error",
            file_path="Demo.swift",
            line=12,
            message="Unclosed '{'",
        )
        self.assertEqual(
            issue.to_dict(),
            {
                "severity": "error",
                "file": "Demo.swift",
                "line": 12,
                "message": "Unclosed '{'",
            },
        )
        with self.assertRaises(dataclasses.FrozenInstanceError):
            issue.line = 99  # type: ignore[misc]

    def test_line_comment_resets_at_newline_and_preserves_subsequent_code(self) -> None:
        src = "// comment with { [\nlet broken = (\n"
        stripped = verify_swift.strip_swift_comments_and_strings(src)
        self.assertIn("let broken = (", stripped)
        self.assertEqual(stripped.count("\n"), 2)

        issues = verify_swift.check_lexical_balance(src, "AfterComment.swift")
        self.assertEqual(len(issues), 1)
        self.assertEqual(issues[0].line, 2)
        self.assertIn("Unclosed '('", issues[0].message)

    def test_block_comment_tracks_exact_line_numbers(self) -> None:
        src = "/* line 1\nline 2\nline 3 */\nlet broken = [\n"
        stripped = verify_swift.strip_swift_comments_and_strings(src)
        self.assertEqual(stripped.count("\n"), 4)
        self.assertIn("let broken = [", stripped)

        issues = verify_swift.check_lexical_balance(src, "BlockLines.swift")
        self.assertEqual(len(issues), 1)
        self.assertEqual(issues[0].line, 4)
        self.assertIn("Unclosed '['", issues[0].message)

    def test_division_and_multiplication_operators_are_not_treated_as_comments(self) -> None:
        src = "let ratio = 10 / 2; let product = 3 * 4\nlet openAfterDiv = 8 / 2; let bad = [\n"
        stripped = verify_swift.strip_swift_comments_and_strings(src)
        self.assertIn("10 / 2", stripped)
        self.assertIn("3 * 4", stripped)
        self.assertIn("let bad = [", stripped)

        issues = verify_swift.check_lexical_balance(src, "Operators.swift")
        self.assertEqual(len(issues), 1)
        self.assertEqual(issues[0].line, 2)
        self.assertIn("Unclosed '['", issues[0].message)

        clean_math = "let x = 2 * 3\nlet y = 10 / 2\n"
        self.assertEqual(verify_swift.check_lexical_balance(clean_math, "CleanMath.swift"), [])

    def test_exact_line_numbers_reported_for_code_lexical_errors(self) -> None:
        src = "let a = 1\nlet b = 2\nlet c = }\n"
        issues = verify_swift.check_lexical_balance(src, "LineNums.swift")
        self.assertEqual(len(issues), 1)
        self.assertEqual(issues[0].line, 3)
        self.assertIn("Unexpected closing '}'", issues[0].message)


class DuplicateTopLevelTypesTests(unittest.TestCase):
    def test_duplicate_type_in_same_target_fails(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            create_minimal_valid_repo(root)
            (root / "OrbitoaApp" / "A.swift").write_text("public struct SharedCard {}\n", encoding="utf-8")
            (root / "OrbitoaApp" / "B.swift").write_text("final class SharedCard {}\n", encoding="utf-8")
            ok, issues = verify_swift.verify_project(root)
            self.assertFalse(ok)
            self.assertTrue(
                any("Duplicate top-level type 'SharedCard'" in i.message for i in issues)
            )

    def test_same_type_across_different_targets_allowed(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            create_minimal_valid_repo(root)
            (root / "OrbitoaApp" / "A.swift").write_text("struct WidgetModel {}\n", encoding="utf-8")
            widgets = root / "OrbitoaWidgets"
            widgets.mkdir(parents=True, exist_ok=True)
            (widgets / "W.swift").write_text("struct WidgetModel {}\n", encoding="utf-8")
            ok, issues = verify_swift.verify_project(root)
            self.assertTrue(ok, f"Unexpected issues: {issues}")

    def test_nested_types_with_same_name_do_not_collide(self) -> None:
        src1 = verify_swift.strip_swift_comments_and_strings("struct OuterA {\n    struct State {}\n}\n")
        src2 = verify_swift.strip_swift_comments_and_strings("struct OuterB {\n    struct State {}\n}\n")
        types1 = verify_swift.extract_top_level_types(src1)
        types2 = verify_swift.extract_top_level_types(src2)
        self.assertEqual([t[1] for t in types1], ["OuterA"])
        self.assertEqual([t[1] for t in types2], ["OuterB"])


class ForbiddenPatternsTests(unittest.TestCase):
    def test_forbidden_patterns_detected(self) -> None:
        samples = [
            ("// TODO: finish this", "TODO"),
            ("// FIXME: broken", "FIXME"),
            ('fatalError("Not implemented yet")', "fatalError"),
            ("let width = UIScreen.main.bounds.width", "UIScreen.main"),
            ("let val = try! decode()", "try!"),
            ("let view = obj as! MyView", "as!"),
            ('let url = URL(string: "https://example.com")!', "URL(string:"),
            ("let item = items.first!", ".first!"),
            ("let item = items.last!", ".last!"),
            ('let token = "sk_live_1234567890abcdef"', "secret"),
        ]
        for code, expected in samples:
            stripped = verify_swift.strip_swift_comments_and_strings(code)
            issues = verify_swift.check_forbidden_patterns(code, stripped, "OrbitoaApp/Sample.swift")
            self.assertTrue(
                len(issues) > 0,
                f"Expected forbidden pattern issue for '{expected}' in: {code}",
            )

    def test_safe_code_does_not_trigger_forbidden_patterns(self) -> None:
        code = """
        import Foundation
        func loadURL() -> URL? {
            let url = URL(string: "https://orbitoaapp.com")
            let first = [1, 2, 3].first
            let last = [1, 2, 3].last
            let label = "Not implemented warning is in string only"
            if !label.isEmpty && first != last {
                return url
            }
            return nil
        }
        """
        stripped = verify_swift.strip_swift_comments_and_strings(code)
        issues = verify_swift.check_forbidden_patterns(code, stripped, "OrbitoaApp/Safe.swift")
        self.assertEqual(issues, [])


class SwiftUIAndSwiftDataTests(unittest.TestCase):
    def test_model_on_struct_fails(self) -> None:
        code = "@Model\nstruct TaskItem {\n    var title: String\n}\n"
        stripped = verify_swift.strip_swift_comments_and_strings(code)
        issues = verify_swift.check_swiftui_swiftdata(stripped, "OrbitoaApp/TaskItem.swift")
        self.assertTrue(any("@Model" in i.message for i in issues))

    def test_model_on_class_passes(self) -> None:
        code = "@Model\nfinal class TaskItem {\n    var title: String = \"\"\n}\n"
        stripped = verify_swift.strip_swift_comments_and_strings(code)
        issues = verify_swift.check_swiftui_swiftdata(stripped, "OrbitoaApp/TaskItem.swift")
        self.assertEqual(issues, [])

    def test_view_struct_without_body_fails(self) -> None:
        code = "import SwiftUI\nstruct EmptyViewBug: View {\n    let title: String\n}\n"
        stripped = verify_swift.strip_swift_comments_and_strings(code)
        issues = verify_swift.check_swiftui_swiftdata(stripped, "OrbitoaApp/EmptyViewBug.swift")
        self.assertTrue(any("body" in i.message for i in issues))

    def test_view_struct_with_body_passes(self) -> None:
        code = "import SwiftUI\nstruct GoodView: View {\n    var body: some View {\n        Text(\"Hi\")\n    }\n}\n"
        stripped = verify_swift.strip_swift_comments_and_strings(code)
        issues = verify_swift.check_swiftui_swiftdata(stripped, "OrbitoaApp/GoodView.swift")
        self.assertEqual(issues, [])

    def test_non_view_struct_with_generic_view_constraint_passes(self) -> None:
        code = "import SwiftUI\nstruct Holder<Content: View> {\n    let content: Content\n}\n"
        stripped = verify_swift.strip_swift_comments_and_strings(code)
        issues = verify_swift.check_swiftui_swiftdata(stripped, "OrbitoaApp/Holder.swift")
        self.assertEqual(issues, [])

    def test_material_without_reduce_transparency_fails(self) -> None:
        code = "import SwiftUI\nstruct GlassCard: View {\n    var body: some View {\n        Text(\"Hi\").background(.ultraThinMaterial)\n    }\n}\n"
        stripped = verify_swift.strip_swift_comments_and_strings(code)
        issues = verify_swift.check_swiftui_swiftdata(stripped, "OrbitoaApp/GlassCard.swift")
        self.assertTrue(any("accessibilityReduceTransparency" in i.message for i in issues))

    def test_glass_effect_with_reduce_transparency_passes(self) -> None:
        code = """
        import SwiftUI
        struct GlassCard: View {
            @Environment(\\.accessibilityReduceTransparency) private var reduceTransparency
            var body: some View {
                Text("Hi").glassEffect()
            }
        }
        """
        stripped = verify_swift.strip_swift_comments_and_strings(code)
        issues = verify_swift.check_swiftui_swiftdata(stripped, "OrbitoaApp/GlassCard.swift")
        self.assertEqual(issues, [])


class ConfigAndParityTests(unittest.TestCase):
    def test_invalid_plist_xml_fails(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            create_minimal_valid_repo(root)
            (root / "OrbitoaApp" / "App" / "Info.plist").write_text("<plist><broken>", encoding="utf-8")
            issues = verify_swift.check_config_and_xml(root)
            self.assertTrue(any("Info.plist" in i.file_path for i in issues))

    def test_missing_required_config_file_fails(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            create_minimal_valid_repo(root)
            (root / "Package.swift").unlink()
            issues = verify_swift.check_config_and_xml(root)
            self.assertTrue(any("Package.swift" in i.file_path or "Package.swift" in i.message for i in issues))

    def test_missing_project_yml_source_path_fails(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            create_minimal_valid_repo(root)
            (root / "project.yml").write_text(
                "name: Orbitoa\ntargets:\n  OrbitoaApp:\n    sources:\n      - path: OrbitoaMissingDir\n",
                encoding="utf-8",
            )
            issues = verify_swift.check_config_and_xml(root)
            self.assertTrue(any("OrbitoaMissingDir" in i.message for i in issues))

    def test_feature_without_tests_fails_parity(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            create_minimal_valid_repo(root)
            feat = root / "OrbitoaApp" / "Features" / "Planner"
            feat.mkdir(parents=True, exist_ok=True)
            (feat / "PlannerView.swift").write_text("struct PlannerView {}\n", encoding="utf-8")
            issues = verify_swift.check_feature_test_parity(root)
            self.assertTrue(any("Planner" in i.message for i in issues))

    def test_feature_with_matching_test_passes_parity(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            create_minimal_valid_repo(root)
            feat = root / "OrbitoaApp" / "Features" / "Planner"
            feat.mkdir(parents=True, exist_ok=True)
            (feat / "PlannerView.swift").write_text("struct PlannerView {}\n", encoding="utf-8")
            feat_tests = root / "OrbitoaAppTests" / "PlannerTests"
            feat_tests.mkdir(parents=True, exist_ok=True)
            (feat_tests / "PlannerTests.swift").write_text(
                "import XCTest\nfinal class PlannerTests: XCTestCase {\n    func testPlan() { XCTAssertEqual(1, 1) }\n}\n",
                encoding="utf-8",
            )
            issues = verify_swift.check_feature_test_parity(root)
            self.assertEqual(issues, [])


class CliAndAuditBranchesTests(unittest.TestCase):
    def test_cli_json_and_audit_branches(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            create_minimal_valid_repo(root)
            (root / "OrbitoaApp" / "Logic.swift").write_text(
                "func check(a: Int, b: Int) -> Bool {\n    guard a >= 0 && b > 0 else { return false }\n    return a == b || a < b\n}\n",
                encoding="utf-8",
            )
            proc = subprocess.run(
                [sys.executable, str(SCRIPTS_DIR / "verify_swift.py"), "--root", str(root), "--strict", "--audit-branches", "--json"],
                capture_output=True,
                text=True,
                check=False,
            )
            self.assertEqual(proc.returncode, 0, proc.stderr + proc.stdout)
            payload = json.loads(proc.stdout)
            self.assertTrue(payload["ok"])
            self.assertGreaterEqual(payload["audit"]["decision_points"], 5)
            self.assertGreaterEqual(payload["audit"]["assertions"], 1)

    def test_cli_files_flag_filters_swift_checks(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            create_minimal_valid_repo(root)
            bad = root / "OrbitoaApp" / "Bad.swift"
            bad.write_text("let x = items.first!\n", encoding="utf-8")
            good = root / "OrbitoaApp" / "Good.swift"
            good.write_text("let y = 42\n", encoding="utf-8")

            rc_good = verify_swift.main(["--root", str(root), "--strict", "--files", str(good)])
            self.assertEqual(rc_good, 0)

            rc_bad = verify_swift.main(["--root", str(root), "--strict", "--files", str(bad)])
            self.assertEqual(rc_bad, 1)

    def test_root_inside_factory_worktree_still_scans_swift_files(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            worktree_root = Path(tmp) / ".factory" / "worktrees" / "story-1"
            worktree_root.mkdir(parents=True, exist_ok=True)
            create_minimal_valid_repo(worktree_root)
            (worktree_root / "OrbitoaApp" / "Broken.swift").write_text("let bad = items.first!\n", encoding="utf-8")

            ok, issues = verify_swift.verify_project(worktree_root, strict=True)
            self.assertFalse(ok)
            self.assertTrue(any(".first!" in i.message for i in issues))

            audit = verify_swift.audit_branches(worktree_root)
            self.assertGreaterEqual(len(audit["files"]), 2)


class IsolatedDefaultArgInitTests(unittest.TestCase):
    def test_main_actor_class_in_init_default_arg_flagged_with_exact_line_and_message(self) -> None:
        src = (
            "@MainActor\n"
            "final class MyService {}\n"
            "\n"
            "final class Consumer {\n"
            "    init(service: MyService = MyService()) {}\n"
            "}\n"
        )
        stripped = verify_swift.strip_swift_comments_and_strings(src)
        isolated = verify_swift.extract_isolated_type_names(stripped)
        self.assertEqual(isolated, {"MyService"})

        issues = verify_swift.check_isolated_default_arg_inits(stripped, isolated, "OrbitoaApp/Consumer.swift")
        self.assertEqual(len(issues), 1)
        self.assertEqual(issues[0].severity, "error")
        self.assertEqual(issues[0].file_path, "OrbitoaApp/Consumer.swift")
        self.assertEqual(issues[0].line, 5)
        self.assertEqual(
            issues[0].message,
            "Isolated type 'MyService' instantiated in default parameter; use 'MyService? = nil' and assign inside the body",
        )

    def test_actor_in_func_default_arg_flagged_with_exact_line_and_message(self) -> None:
        src = (
            "public actor EngineActor {}\n"
            "\n"
            "struct Runner {\n"
            "    func run(\n"
            "        engine: EngineActor = EngineActor()\n"
            "    ) {}\n"
            "}\n"
        )
        stripped = verify_swift.strip_swift_comments_and_strings(src)
        isolated = verify_swift.extract_isolated_type_names(stripped)
        self.assertEqual(isolated, {"EngineActor"})

        issues = verify_swift.check_isolated_default_arg_inits(stripped, isolated, "OrbitoaApp/Runner.swift")
        self.assertEqual(len(issues), 1)
        self.assertEqual(issues[0].severity, "error")
        self.assertEqual(issues[0].line, 5)
        self.assertEqual(
            issues[0].message,
            "Isolated type 'EngineActor' instantiated in default parameter; use 'EngineActor? = nil' and assign inside the body",
        )

    def test_main_actor_struct_in_init_default_arg_flagged(self) -> None:
        src = (
            "@MainActor\n"
            "struct IsolatedConfig {\n"
            "    var flag = true\n"
            "}\n"
            "struct Holder {\n"
            "    init(config: IsolatedConfig = IsolatedConfig()) {}\n"
            "}\n"
        )
        stripped = verify_swift.strip_swift_comments_and_strings(src)
        isolated = verify_swift.extract_isolated_type_names(stripped)
        self.assertIn("IsolatedConfig", isolated)

        issues = verify_swift.check_isolated_default_arg_inits(stripped, isolated, "OrbitoaApp/Holder.swift")
        self.assertEqual(len(issues), 1)
        self.assertEqual(issues[0].line, 6)
        self.assertIn("IsolatedConfig", issues[0].message)

    def test_optional_nil_default_assigned_in_body_passes(self) -> None:
        src = (
            "@MainActor\n"
            "final class MyService {}\n"
            "\n"
            "final class Consumer {\n"
            "    private let service: MyService\n"
            "    init(service: MyService? = nil) {\n"
            "        self.service = service ?? MyService()\n"
            "    }\n"
            "}\n"
        )
        stripped = verify_swift.strip_swift_comments_and_strings(src)
        isolated = verify_swift.extract_isolated_type_names(stripped)
        issues = verify_swift.check_isolated_default_arg_inits(stripped, isolated, "OrbitoaApp/Consumer.swift")
        self.assertEqual(issues, [])

    def test_non_isolated_struct_and_class_default_arg_passes(self) -> None:
        src = (
            "struct PlainConfig {}\n"
            "final class PlainHelper {}\n"
            "@MainActor\n"
            "func unrelatedMainActorFunc() {}\n"
            "struct StillPlain {}\n"
            "\n"
            "struct Consumer {\n"
            "    init(\n"
            "        config: PlainConfig = PlainConfig(),\n"
            "        helper: PlainHelper = PlainHelper(),\n"
            "        plain: StillPlain = StillPlain()\n"
            "    ) {}\n"
            "}\n"
        )
        stripped = verify_swift.strip_swift_comments_and_strings(src)
        isolated = verify_swift.extract_isolated_type_names(stripped)
        self.assertEqual(isolated, set())
        issues = verify_swift.check_isolated_default_arg_inits(stripped, isolated, "OrbitoaApp/Consumer.swift")
        self.assertEqual(issues, [])

    def test_commented_out_and_string_literal_default_arg_ignored(self) -> None:
        src = (
            "@MainActor\n"
            "final class MyService {}\n"
            "\n"
            "struct Consumer {\n"
            "    // init(service: MyService = MyService()) {}\n"
            "    /* func helper(service: MyService = MyService()) {} */\n"
            '    let example = "init(service: MyService = MyService()) {}"\n'
            "    // @MainActor\n"
            "    struct PlainBox {}\n"
            "    init(box: PlainBox = PlainBox()) {}\n"
            "}\n"
        )
        stripped = verify_swift.strip_swift_comments_and_strings(src)
        isolated = verify_swift.extract_isolated_type_names(stripped)
        self.assertEqual(isolated, {"MyService"})
        issues = verify_swift.check_isolated_default_arg_inits(stripped, isolated, "OrbitoaApp/Consumer.swift")
        self.assertEqual(issues, [])

    def test_cross_file_verify_project_full_and_single_file_scan(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            create_minimal_valid_repo(root)
            service_file = root / "OrbitoaApp" / "MyService.swift"
            service_file.write_text(
                "@MainActor\n@Observable\nfinal class MyService {}\n",
                encoding="utf-8",
            )
            consumer_file = root / "OrbitoaApp" / "ConsumerViewModel.swift"
            consumer_file.write_text(
                "final class ConsumerViewModel {\n    init(service: MyService = MyService()) {}\n}\n",
                encoding="utf-8",
            )

            ok_full, issues_full = verify_swift.verify_project(root, strict=True)
            self.assertFalse(ok_full)
            self.assertEqual(len(issues_full), 1)
            self.assertEqual(issues_full[0].file_path, "OrbitoaApp/ConsumerViewModel.swift")
            self.assertEqual(issues_full[0].line, 2)
            self.assertIn("MyService", issues_full[0].message)

            ok_single, issues_single = verify_swift.verify_project(
                root,
                files=[consumer_file],
                strict=True,
            )
            self.assertFalse(ok_single)
            self.assertEqual(len(issues_single), 1)
            self.assertEqual(issues_single[0].file_path, "OrbitoaApp/ConsumerViewModel.swift")
            self.assertEqual(issues_single[0].line, 2)
            self.assertIn("MyService", issues_single[0].message)

    def test_multiple_parameters_with_nested_parens_before_offending_default_arg(self) -> None:
        src = (
            "@MainActor\n"
            "final class MyService {}\n"
            "\n"
            "struct ButtonRow {\n"
            "    init(\n"
            "        title: String = String(describing: 1),\n"
            "        onTap: () -> Void = {},\n"
            "        service: MyService = MyService()\n"
            "    ) {}\n"
            "}\n"
        )
        stripped = verify_swift.strip_swift_comments_and_strings(src)
        isolated = verify_swift.extract_isolated_type_names(stripped)
        issues = verify_swift.check_isolated_default_arg_inits(stripped, isolated, "OrbitoaApp/ButtonRow.swift")
        self.assertEqual(len(issues), 1)
        self.assertEqual(issues[0].line, 8)
        self.assertIn("MyService", issues[0].message)

    def test_main_actor_enum_failable_init_and_external_file_outside_root(self) -> None:
        src = (
            "@MainActor\n"
            "public enum IsolatedMode { case fast }\n"
            "\n"
            "class Base {\n"
            "    init(flag: Bool) {}\n"
            "}\n"
            "final class Sub: Base {\n"
            "    init?(mode: IsolatedMode = IsolatedMode(), flag: Bool = 1 == 2) {\n"
            "        super.init(flag: flag)\n"
            "    }\n"
            "    func make<T>(mode: IsolatedMode = IsolatedMode()) {}\n"
            "}\n"
        )
        stripped = verify_swift.strip_swift_comments_and_strings(src)
        isolated = verify_swift.extract_isolated_type_names(stripped)
        self.assertEqual(isolated, {"IsolatedMode"})
        issues = verify_swift.check_isolated_default_arg_inits(stripped, isolated, "OrbitoaApp/Sub.swift")
        self.assertEqual([i.line for i in issues], [8, 11])

        with tempfile.TemporaryDirectory() as repo_tmp, tempfile.TemporaryDirectory() as ext_tmp:
            root = Path(repo_tmp)
            create_minimal_valid_repo(root)
            ext_file = Path(ext_tmp) / "External.swift"
            ext_file.write_text(
                "@MainActor final class ExtService {}\nstruct ExtUser { init(s: ExtService = ExtService()) {} }\n",
                encoding="utf-8",
            )
            ok, ext_issues = verify_swift.verify_project(root, files=[ext_file], strict=True)
            self.assertFalse(ok)
            self.assertEqual(len(ext_issues), 1)
            self.assertEqual(ext_issues[0].line, 2)
            self.assertIn("ExtService", ext_issues[0].message)

    def test_find_matching_paren_exact_indices_and_unclosed_fallback(self) -> None:
        self.assertEqual(verify_swift._find_matching_paren("()", 0), 2)
        self.assertEqual(verify_swift._find_matching_paren("(a(b)c)rest", 0), 7)
        self.assertEqual(verify_swift._find_matching_paren("(unclosed", 0), 9)

    def test_isolated_instantiation_in_body_and_comparison_default_not_flagged(self) -> None:
        src = (
            "@MainActor\n"
            "final class MyService {\n"
            "    static func <= (lhs: Int, rhs: MyService) -> Bool { true }\n"
            "    static func >= (lhs: Int, rhs: MyService) -> Bool { true }\n"
            "}\n"
            "\n"
            "struct Builder {\n"
            "    init(x: Int = 1, lt: Bool = 1 <= MyService(), gt: Bool = 1 >= MyService()) {\n"
            "        let local = MyService()\n"
            "        _ = local\n"
            "    }\n"
            "    func build(x: Int = 1) {\n"
            "        let local = MyService()\n"
            "        _ = local\n"
            "    }\n"
            "}\n"
        )
        stripped = verify_swift.strip_swift_comments_and_strings(src)
        isolated = verify_swift.extract_isolated_type_names(stripped)
        self.assertEqual(isolated, {"MyService"})
        issues = verify_swift.check_isolated_default_arg_inits(stripped, isolated, "OrbitoaApp/Builder.swift")
        self.assertEqual(issues, [])

    def test_attributed_mixed_case_digit_types_and_operator_func_signatures(self) -> None:
        src = (
            "@globalActor actor eXample2Actor {}\n"
            "@MainActor\n"
            "struct myService2 {}\n"
            "\n"
            "struct Ops {\n"
            "    func Make2(a: eXample2Actor = eXample2Actor()) {}\n"
            "    func mB2(b: myService2 = myService2()) {}\n"
            "    static func != (lhs: Ops, rhs: myService2 = myService2()) -> Bool { true }\n"
            "    static func < (lhs: Ops, rhs: myService2 = myService2()) -> Bool { true }\n"
            "    static func > (lhs: Ops, rhs: myService2 = myService2()) -> Bool { true }\n"
            "}\n"
        )
        stripped = verify_swift.strip_swift_comments_and_strings(src)
        isolated = verify_swift.extract_isolated_type_names(stripped)
        self.assertEqual(isolated, {"eXample2Actor", "myService2"})
        issues = verify_swift.check_isolated_default_arg_inits(stripped, isolated, "OrbitoaApp/Ops.swift")
        self.assertEqual([i.line for i in issues], [6, 7, 8, 9, 10])


class SwiftDataEntitlementSafetyTests(unittest.TestCase):
    def test_safe_url_backed_config_passes(self) -> None:
        src = (
            "let config = ModelConfiguration(\n"
            "    schema: schema,\n"
            "    url: storeURL,\n"
            "    cloudKitDatabase: .none\n"
            ")\n"
        )
        stripped = verify_swift.strip_swift_comments_and_strings(src)
        issues = verify_swift.check_swiftdata_entitlement_safety(stripped, "OrbitoaApp/Store.swift")
        self.assertEqual(issues, [])

    def test_safe_in_memory_config_with_explicit_none_passes(self) -> None:
        src = (
            "let config = ModelConfiguration(\n"
            "    schema: schema,\n"
            "    isStoredInMemoryOnly: true,\n"
            "    groupContainer: .none,\n"
            "    cloudKitDatabase: .none\n"
            ")\n"
        )
        stripped = verify_swift.strip_swift_comments_and_strings(src)
        issues = verify_swift.check_swiftdata_entitlement_safety(stripped, "OrbitoaApp/Store.swift")
        self.assertEqual(issues, [])

    def test_group_container_identifier_flagged_with_exact_line_and_message(self) -> None:
        src = (
            "func makeConfig(schema: Schema) -> ModelConfiguration {\n"
            "    return ModelConfiguration(\n"
            "        schema: schema,\n"
            '        groupContainer: .identifier("group.com.orbitoa.shared"),\n'
            "        cloudKitDatabase: .none\n"
            "    )\n"
            "}\n"
        )
        stripped = verify_swift.strip_swift_comments_and_strings(src)
        issues = verify_swift.check_swiftdata_entitlement_safety(stripped, "OrbitoaApp/Store.swift")
        self.assertEqual(len(issues), 1)
        self.assertEqual(issues[0].severity, "error")
        self.assertEqual(issues[0].file_path, "OrbitoaApp/Store.swift")
        self.assertEqual(issues[0].line, 2)
        self.assertEqual(
            issues[0].message,
            "ModelConfiguration must not use groupContainer .identifier or .automatic; "
            "resolve containerURL and pass url: or groupContainer: .none",
        )

    def test_group_container_automatic_flagged(self) -> None:
        src = (
            "let a = 1\n"
            "let config = ModelConfiguration(schema: schema, groupContainer: .automatic, cloudKitDatabase: .none)\n"
        )
        stripped = verify_swift.strip_swift_comments_and_strings(src)
        issues = verify_swift.check_swiftdata_entitlement_safety(stripped, "OrbitoaApp/Store.swift")
        self.assertEqual(len(issues), 1)
        self.assertEqual(issues[0].severity, "error")
        self.assertEqual(issues[0].line, 2)
        self.assertEqual(
            issues[0].message,
            "ModelConfiguration must not use groupContainer .identifier or .automatic; "
            "resolve containerURL and pass url: or groupContainer: .none",
        )

    def test_missing_or_non_none_cloudkit_database_flagged(self) -> None:
        missing_src = (
            "let config = ModelConfiguration(\n"
            "    schema: schema,\n"
            "    url: storeURL\n"
            ")\n"
        )
        missing_issues = verify_swift.check_swiftdata_entitlement_safety(
            verify_swift.strip_swift_comments_and_strings(missing_src),
            "OrbitoaApp/Store.swift",
        )
        self.assertEqual(len(missing_issues), 1)
        self.assertEqual(missing_issues[0].severity, "error")
        self.assertEqual(missing_issues[0].line, 1)
        self.assertEqual(
            missing_issues[0].message,
            "ModelConfiguration must explicitly set cloudKitDatabase: .none to avoid entitlement crashes",
        )

        auto_src = (
            "let c = ModelConfiguration(schema: schema, url: storeURL, cloudKitDatabase: .automatic)\n"
        )
        auto_issues = verify_swift.check_swiftdata_entitlement_safety(
            verify_swift.strip_swift_comments_and_strings(auto_src),
            "OrbitoaApp/Store.swift",
        )
        self.assertEqual(len(auto_issues), 1)
        self.assertEqual(auto_issues[0].line, 1)
        self.assertEqual(
            auto_issues[0].message,
            "ModelConfiguration must explicitly set cloudKitDatabase: .none to avoid entitlement crashes",
        )

    def test_non_url_config_omitting_group_container_flagged(self) -> None:
        src = (
            "let config = ModelConfiguration(\n"
            "    schema: schema,\n"
            "    isStoredInMemoryOnly: true,\n"
            "    cloudKitDatabase: .none\n"
            ")\n"
        )
        stripped = verify_swift.strip_swift_comments_and_strings(src)
        issues = verify_swift.check_swiftdata_entitlement_safety(stripped, "OrbitoaApp/Store.swift")
        self.assertEqual(len(issues), 1)
        self.assertEqual(issues[0].severity, "error")
        self.assertEqual(issues[0].line, 1)
        self.assertEqual(
            issues[0].message,
            "Non-URL ModelConfiguration must explicitly set groupContainer: .none",
        )

    def test_word_boundaries_empty_args_and_multiple_calls(self) -> None:
        src = (
            "let x = MyModelConfiguration(foo: 1)\n"
            "let empty = ModelConfiguration()\n"
            "let suffix = ModelConfiguration(myurl: storeURL, mycloudKitDatabase: .none)\n"
            'let bothBad = ModelConfiguration(groupContainer: .identifier("g"))\n'
        )
        stripped = verify_swift.strip_swift_comments_and_strings(src)
        issues = verify_swift.check_swiftdata_entitlement_safety(stripped, "OrbitoaApp/Store.swift")
        self.assertEqual(
            [(i.line, i.message) for i in issues],
            [
                (2, "ModelConfiguration must explicitly set cloudKitDatabase: .none to avoid entitlement crashes"),
                (2, "Non-URL ModelConfiguration must explicitly set groupContainer: .none"),
                (3, "ModelConfiguration must explicitly set cloudKitDatabase: .none to avoid entitlement crashes"),
                (3, "Non-URL ModelConfiguration must explicitly set groupContainer: .none"),
                (
                    4,
                    "ModelConfiguration must not use groupContainer .identifier or .automatic; "
                    "resolve containerURL and pass url: or groupContainer: .none",
                ),
                (4, "ModelConfiguration must explicitly set cloudKitDatabase: .none to avoid entitlement crashes"),
            ],
        )

    def test_comments_and_strings_containing_model_configuration_ignored(self) -> None:
        src = (
            "// ModelConfiguration(schema: schema)\n"
            "/* ModelConfiguration(groupContainer: .automatic) */\n"
            'let note = "ModelConfiguration(isStoredInMemoryOnly: true)"\n'
            'let escaped = "prefix \\"ModelConfiguration()\\" suffix"\n'
        )
        stripped = verify_swift.strip_swift_comments_and_strings(src)
        issues = verify_swift.check_swiftdata_entitlement_safety(stripped, "OrbitoaApp/Store.swift")
        self.assertEqual(issues, [])

    def test_boundary_variants_start_at_zero_multiline_paren_and_prior_tokens(self) -> None:
        # Starts at index 0 (kills pos = 1 mutation)
        at_zero = verify_swift.check_swiftdata_entitlement_safety(
            "ModelConfiguration()",
            "OrbitoaApp/Store.swift",
        )
        self.assertEqual(len(at_zero), 2)
        self.assertEqual([i.line for i in at_zero], [1, 1])

        # Word-boundary suffixes/prefixes that must not match safe or unsafe patterns
        boundary_src = (
            "let safePrefixSuffix = ModelConfiguration(\n"
            "    url: storeURL,\n"
            "    mygroupContainer: .automatic,\n"
            "    groupContainer: .automaticMode,\n"
            "    cloudKitDatabase: .none\n"
            ")\n"
            "let safeIdentSuffix = ModelConfiguration(\n"
            "    url: storeURL,\n"
            '    groupContainer: .identifierCustom("g"),\n'
            "    cloudKitDatabase: .none\n"
            ")\n"
            "let nestedParen = ModelConfiguration(\n"
            "    url: makeURL(ModelConfiguration()),\n"
            "    cloudKitDatabase: .none\n"
            ")\n"
        )
        self.assertEqual(
            verify_swift.check_swiftdata_entitlement_safety(
                verify_swift.strip_swift_comments_and_strings(boundary_src),
                "OrbitoaApp/Store.swift",
            ),
            [],
        )

        # Suffixes on .none must not satisfy cloudKitDatabase: .none or groupContainer: .none
        bad_suffixes_src = (
            "let a = ModelConfiguration(url: storeURL, cloudKitDatabase: .noneYet)\n"
            "let b = ModelConfiguration(mygroupContainer: .none, cloudKitDatabase: .none)\n"
            "let c = ModelConfiguration(groupContainer: .noneYet, cloudKitDatabase: .none)\n"
        )
        bad_suffix_issues = verify_swift.check_swiftdata_entitlement_safety(
            verify_swift.strip_swift_comments_and_strings(bad_suffixes_src),
            "OrbitoaApp/Store.swift",
        )
        self.assertEqual(
            [(i.line, i.message) for i in bad_suffix_issues],
            [
                (1, "ModelConfiguration must explicitly set cloudKitDatabase: .none to avoid entitlement crashes"),
                (2, "Non-URL ModelConfiguration must explicitly set groupContainer: .none"),
                (3, "Non-URL ModelConfiguration must explicitly set groupContainer: .none"),
            ],
        )

        # Prior safe tokens must not leak into subsequent ModelConfiguration(), and '(' on next line reports match.start() line
        prior_and_multiline = (
            "let prior = helper(url: storeURL, groupContainer: .none, cloudKitDatabase: .none)\n"
            "let bad = ModelConfiguration\n"
            "(\n"
            "    isStoredInMemoryOnly: true\n"
            ")\n"
        )
        prior_issues = verify_swift.check_swiftdata_entitlement_safety(
            verify_swift.strip_swift_comments_and_strings(prior_and_multiline),
            "OrbitoaApp/Store.swift",
        )
        self.assertEqual(
            [(i.line, i.message) for i in prior_issues],
            [
                (2, "ModelConfiguration must explicitly set cloudKitDatabase: .none to avoid entitlement crashes"),
                (2, "Non-URL ModelConfiguration must explicitly set groupContainer: .none"),
            ],
        )

    def test_verify_project_checks_production_files_only_not_tests(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            create_minimal_valid_repo(root)
            (root / "OrbitoaApp" / "CommentsOnly.swift").write_text(
                "import SwiftData\n"
                "// ModelConfiguration(isStoredInMemoryOnly: true)\n"
                'let sample = "ModelConfiguration(groupContainer: .automatic)"\n',
                encoding="utf-8",
            )
            (root / "OrbitoaAppTests" / "StoreTests.swift").write_text(
                "import XCTest\n"
                "import SwiftData\n"
                "final class StoreTests: XCTestCase {\n"
                "    func testInMemory() throws {\n"
                "        _ = ModelConfiguration(isStoredInMemoryOnly: true)\n"
                "        XCTAssertTrue(true)\n"
                "    }\n"
                "}\n",
                encoding="utf-8",
            )
            ok_tests_only, issues_tests_only = verify_swift.verify_project(root, strict=True)
            self.assertTrue(ok_tests_only, f"Unexpected issues: {issues_tests_only}")

            (root / "OrbitoaApp" / "Store.swift").write_text(
                "import SwiftData\nlet c = ModelConfiguration(isStoredInMemoryOnly: true)\n",
                encoding="utf-8",
            )
            ok_app, issues_app = verify_swift.verify_project(root, strict=True)
            self.assertFalse(ok_app)
            self.assertEqual(len(issues_app), 2)
            self.assertTrue(all(i.file_path == "OrbitoaApp/Store.swift" for i in issues_app))

            (root / "OrbitoaApp" / "Store.swift").unlink()
            widgets_dir = root / "OrbitoaWidgets"
            widgets_dir.mkdir(parents=True, exist_ok=True)
            (widgets_dir / "WidgetStore.swift").write_text(
                "import SwiftData\nlet w = ModelConfiguration(schema: schema, groupContainer: .automatic, cloudKitDatabase: .none)\n",
                encoding="utf-8",
            )
            ok_widget, issues_widget = verify_swift.verify_project(root, strict=True)
            self.assertFalse(ok_widget)
            self.assertEqual(len(issues_widget), 1)
            self.assertEqual(issues_widget[0].file_path, "OrbitoaWidgets/WidgetStore.swift")


if __name__ == "__main__":
    unittest.main()
class LegacyBrandNameTests(unittest.TestCase):
    def test_orbitoa_canonical_names_pass(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "OrbitoaApp").mkdir()
            (root / "OrbitoaApp" / "OrbitoaApp.swift").write_text(
                "import SwiftUI\nstruct OrbitoaApp: App { var body: some Scene { WindowGroup { EmptyView() } } }\n",
                encoding="utf-8",
            )
            (root / "project.yml").write_text("name: Orbitoa\n", encoding="utf-8")
            issues = verify_swift.check_legacy_brand_names(root)
            self.assertEqual(issues, [])

    def test_legacy_yolloa_reference_is_rejected(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "OrbitoaApp").mkdir()
            (root / "OrbitoaApp" / "Legacy.swift").write_text(
                "let legacyName = \"Yolloa\"\n",
                encoding="utf-8",
            )
            issues = verify_swift.check_legacy_brand_names(root)
            self.assertEqual(len(issues), 1)
            self.assertEqual(issues[0].severity, "error")
            self.assertIn("Orbitoa", issues[0].message)
