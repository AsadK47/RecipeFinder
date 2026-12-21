"""Tests for tools/source-traps-check.py. Run from the repo root: python3 -m unittest tools/test_source_traps_check.py"""
import importlib.util, io, os, unittest
from contextlib import redirect_stdout

_spec = importlib.util.spec_from_file_location(
    "source_traps_check", os.path.join(os.path.dirname(os.path.abspath(__file__)), "source-traps-check.py"))
check = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(check)

APP = "RecipeFinder/Models/X.swift"
TEST = "RecipeFinderTests/Models/XTests.swift"
TRAPS = check.load_traps()


def rules(path, text, allowed=frozenset()):
    return [p.split(" ")[1] for p in check.trap_problems(path, text, TRAPS, allowed)]


PBX = """/* Begin PBXSourcesBuildPhase section */
\t\tAAAAAAAAAAAAAAAAAAAAAAAA /* Sources */ = {
\t\t\tfiles = (
\t\t\t\t111111111111111111111111 /* App.swift in Sources */,
\t\t\t\t222222222222222222222222 /* Model.xcdatamodeld in Sources */,
\t\t\t);
\t\t};
\t\tBBBBBBBBBBBBBBBBBBBBBBBB /* Sources */ = {
\t\t\tfiles = (
\t\t\t\t333333333333333333333333 /* AppTests.swift in Sources */,
\t\t\t\t444444444444444444444444 /* App.swift in Sources */,
\t\t\t);
\t\t};
/* End PBXSourcesBuildPhase section */
"""
TARGETS = {"RecipeFinder": "AAAAAAAAAAAAAAAAAAAAAAAA", "RecipeFinderTests": "BBBBBBBBBBBBBBBBBBBBBBBB"}


class SourceTrapsCheckTests(unittest.TestCase):
    def test_committed_sources_pass(self):
        out = io.StringIO()
        with redirect_stdout(out):
            code = check.main()
        self.assertEqual(code, 0, out.getvalue())

    def test_every_trap_has_a_planted_example_that_fails(self):
        for trap in TRAPS:
            path = TEST if any(s.startswith("RecipeFinderTests") for s in trap["scope"]) else APP
            self.assertIn(trap["id"], rules(path, trap["example"]), trap["id"])

    def test_planted_traps_fail(self):
        self.assertEqual(rules(APP, "let x = try! decode()"), ["try-bang"])
        self.assertEqual(rules(APP, '    print("hi")'), ["print"])
        self.assertEqual(rules(APP, "debugPrint(x)"), ["print"])
        self.assertEqual(rules(APP, "NavigationView {"), ["navigation-view"])
        self.assertEqual(rules(APP, "import Combine"), ["combine"])
        self.assertEqual(rules(APP, ".onReceive(NotificationCenter.default.publisher(for: .x)) { _ in }"),
                         ["notification-publisher"])
        self.assertEqual(rules(TEST, "let d = UserDefaults(suiteName: UUID().uuidString)!"), ["defaults-force-unwrap"])
        self.assertEqual(rules(TEST, "#expect(updates.allSatisfy(\\.isSampleRecipe))"), ["expect-keypath"])
        self.assertEqual(rules(TEST, "#expect(!rows.contains(\\.flag), \"none flagged\")"), ["expect-keypath"])
        self.assertEqual(rules(TEST, "let now = Date()\nlet c = Calendar.current"), ["date-with-calendar"])

    def test_safe_code_passes(self):
        self.assertEqual(rules(APP, "let x = try decode()\nlet y = try? decode()"), [])
        self.assertEqual(rules(APP, 'logger.info("print(x)")\nlet fp = fingerprint(x)\nfunc reprint() {}'), [])
        self.assertEqual(rules(APP, '#"^(print( recipe)?|share)"#'), [])
        self.assertEqual(rules(APP, "NavigationStack {\nimport CombineHelpers"), [])
        self.assertEqual(rules(TEST, "#expect(rows.map(\\.index) == [0, 2])"), [])
        self.assertEqual(rules(TEST, "#expect(rows.allSatisfy { $0.flag })"), [])
        self.assertEqual(rules(TEST, "let now = Date()"), [])
        self.assertEqual(rules(TEST, "let c = Calendar.current"), [])

    def test_scope_keeps_test_diagnostics_and_app_rules_apart(self):
        self.assertEqual(rules(TEST, 'print("SEED CORPUS QUALITY")'), [])
        self.assertEqual(rules(APP, "let now = Date()\nlet c = Calendar.current"), [])

    def test_comments_and_multiline_strings_are_skipped(self):
        self.assertEqual(rules(APP, "// try! is banned\n/* NavigationView\n print(x) */\nlet a = 1"), [])
        self.assertEqual(rules(APP, 'let s = """\nprint(x)\nNavigationView\n"""\nlet b = 2'), [])
        self.assertEqual(rules(APP, 'let s = "a" /* c */ ; print(s)'), ["print"])

    def test_interpolation_is_code(self):
        self.assertEqual(rules(APP, 'let s = "\\(try! f())"'), ["try-bang"])
        self.assertEqual(rules(APP, 'let s = "a \\(x.map { "\\($0)" }) print(b)"'), [])

    def test_raw_strings(self):
        self.assertEqual(rules(APP, 'let r = #"say "NavigationView" ok"#'), [])
        self.assertEqual(rules(APP, 'let sep = #"\\"#; let x = try! f()'), ["try-bang"])
        self.assertEqual(rules(APP, 'let r = #"""\nprint(x) "\n"""#\nlet y = 1'), [])

    def test_nested_block_comments_and_escaped_quotes(self):
        self.assertEqual(rules(APP, "/* a /* b */ print(x) */"), [])
        self.assertEqual(rules(APP, 'let s = """\n a \\""" print(x)\n"""'), [])

    def test_trap_edges(self):
        self.assertEqual(rules(APP, 'Swift.print("x")'), ["print"])
        self.assertEqual(rules(APP, "@_exported import Combine"), ["combine"])
        self.assertEqual(rules(APP, "import struct Combine.AnyPublisher"), ["combine"])
        self.assertEqual(rules(TEST, "let d = UserDefaults(suiteName: n) ?? .standard; let y = z()!"), [])
        self.assertEqual(rules(TEST, "let n = Date.now\nlet c = Calendar.current"), ["date-with-calendar"])

    def test_quoted_target_names(self):
        pbx = ('isa = PBXNativeTarget;\nbuildPhases = (\nAAAAAAAAAAAAAAAAAAAAAAAA /* Sources */,\n);\nname = "Share Ext";\n'
               'isa = PBXNativeTarget;\nbuildPhases = (\nBBBBBBBBBBBBBBBBBBBBBBBB /* Sources */,\n);\nname = App;\n')
        self.assertEqual(check.target_phases(pbx), {"Share Ext": "AAAAAAAAAAAAAAAAAAAAAAAA",
                                                    "App": "BBBBBBBBBBBBBBBBBBBBBBBB"})

    def test_escaped_quote_stays_in_string(self):
        self.assertEqual(rules(APP, 'let s = "a\\"b"; print(s)'), ["print"])

    def test_allowlist_excuses_up_to_its_count(self):
        one = "let d = UserDefaults(suiteName: \"x\")!\n"
        allowed = {(TEST, "defaults-force-unwrap"): 1}
        self.assertEqual(rules(TEST, one + "let e = try! f()", allowed), ["try-bang"])
        self.assertEqual(rules(TEST, one + one, allowed), ["defaults-force-unwrap"])

    def test_allowlist_count_must_match(self):
        allowed = {(TEST, "print"): 2, (APP, "print"): 1, (APP, "combine"): 1}
        counts = {(TEST, "print"): 1, (APP, "print"): 1}
        problems = check.allowlist_problems(allowed, counts)
        self.assertEqual(len(problems), 2, problems)
        self.assertTrue(any("×1" in p and TEST in p for p in problems), problems)
        self.assertTrue(any("combine" in p and "drop the line" in p for p in problems), problems)

    def test_allowlist_needs_known_rule_count_and_reason(self):
        ids = {t["id"] for t in TRAPS}
        allowed, errors = check.load_allowlist(
            f"# c\n{TEST} print ×3 — diagnostics\n{TEST} nope ×1 — x\n{TEST} print ×1\n{TEST} print — no count\n", ids)
        self.assertEqual(allowed, {(TEST, "print"): 3})
        self.assertEqual(len(errors), 3)

    def test_untracked_swift_files_are_checked(self):
        self.assertIn("--others", " ".join(check.LIST_COMMANDS[-1]))

    def test_pbxproj_gate_flags_unregistered_and_stale_files(self):
        on_disk = ["RecipeFinder/App.swift", "RecipeFinder/New.swift", "RecipeFinderTests/AppTests.swift"]
        self.assertEqual(check.pbxproj_problems(PBX, on_disk, TARGETS), [
            "RecipeFinder/New.swift is not in the RecipeFinder target's Sources — register it in project.pbxproj"])
        problems = check.pbxproj_problems(PBX, ["RecipeFinder/New.swift", "RecipeFinderTests/AppTests.swift"], TARGETS)
        self.assertTrue(any("App.swift" in p and "no such file" in p for p in problems), problems)

    def test_pbxproj_gate_needs_each_target_phase(self):
        problems = check.pbxproj_problems(PBX, [], {"RecipeFinderUITests": "CCCCCCCCCCCCCCCCCCCCCCCC"})
        self.assertTrue(problems and "Sources phase" in problems[0], problems)

    def test_launch_argument_typed_as_a_string_fails(self):
        ui = "RecipeFinderUITests/SomeUITests.swift"
        self.assertEqual(len(check.launch_argument_problems(ui, 'app.launchArguments += ["-ui-testing"]')), 1)
        self.assertEqual(len(check.launch_argument_problems(APP, 'args.contains("-seed-cookbook")')), 1)
        self.assertEqual(len(check.launch_argument_problems(ui, 'app.launchArguments.append("-ui-\\(mode)")')), 1)
        self.assertEqual(check.launch_argument_problems(ui, 'app.launchArguments += LaunchArgument.list(.uiTesting)'), [])
        self.assertEqual(check.launch_argument_problems(APP, 'for s in ["", "-wal", "-shm"] {}'), [])
        self.assertEqual(check.launch_argument_problems(ui, '["-UIPreferredContentSizeCategoryName", "x"]'), [])
        home = "RecipeFinder/Utilities/Helpers/LaunchArgument.swift"
        self.assertEqual(check.launch_argument_problems(home, 'case uiTesting = "-ui-testing"'), [])
        other = "RecipeFinder/Utilities/Helpers/LaunchArgumentHelper.swift"
        self.assertEqual(len(check.launch_argument_problems(other, 'x = "-ui-testing"')), 1)

    def test_launch_argument_from_the_enum_fails_whatever_its_prefix(self):
        values = check.launch_argument_values()
        self.assertIn("-ui-testing", values)
        self.assertEqual(len(check.launch_argument_problems(APP, 'a.contains("-demo-x")', {"-demo-x"})), 1)
        self.assertEqual(check.launch_argument_problems(APP, 'a.contains("-demo-xy")', {"-demo-x"}), [])


if __name__ == "__main__":
    unittest.main()
