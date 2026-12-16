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

    def test_allowlist_excuses_file_and_rule(self):
        allowed = {(TEST, "defaults-force-unwrap")}
        text = "let d = UserDefaults(suiteName: \"x\")!\nlet e = try! f()"
        self.assertEqual(rules(TEST, text, allowed), ["try-bang"])

    def test_allowlist_needs_known_rule_and_reason(self):
        ids = {t["id"] for t in TRAPS}
        allowed, errors = check.load_allowlist(f"# c\n{TEST} print — diagnostics\n{TEST} nope — x\n{TEST} print\n", ids)
        self.assertEqual(allowed, {(TEST, "print")})
        self.assertEqual(len(errors), 2)

    def test_pbxproj_gate_flags_unregistered_and_stale_files(self):
        on_disk = ["RecipeFinder/App.swift", "RecipeFinder/New.swift", "RecipeFinderTests/AppTests.swift"]
        self.assertEqual(check.pbxproj_problems(PBX, on_disk, TARGETS), [
            "RecipeFinder/New.swift is not in the RecipeFinder target's Sources — register it in project.pbxproj"])
        problems = check.pbxproj_problems(PBX, ["RecipeFinder/New.swift", "RecipeFinderTests/AppTests.swift"], TARGETS)
        self.assertTrue(any("App.swift" in p and "no such file" in p for p in problems), problems)

    def test_pbxproj_gate_needs_each_target_phase(self):
        problems = check.pbxproj_problems(PBX, [], {"RecipeFinderUITests": "CCCCCCCCCCCCCCCCCCCCCCCC"})
        self.assertTrue(problems and "Sources phase" in problems[0], problems)


if __name__ == "__main__":
    unittest.main()
