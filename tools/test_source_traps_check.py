"""Tests for tools/source-traps-check.py. Run from the repo root: python3 -m unittest tools/test_source_traps_check.py"""
import importlib.util, io, os, unittest
from contextlib import redirect_stdout
from unittest import mock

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


def table(row, count, tail=""):
    """A test whose `arguments:` list holds `count` copies of `row`, starting on line 2."""
    rows = ",\n".join([f"        {row}"] * count)
    return f'struct T {{\n    @Test("t (a)", arguments: [\n{rows},\n    ]{tail})\n    func f() {{}}\n}}\n'


class UntypedTestTableTests(unittest.TestCase):
    """The shapes Xcode gave up on: Build & Test 51277794136, 52515811236 and 52522828095 (AGENT_LESSONS 83)."""

    MIXED = '("about flour, (x) [y]", 200, "g", "Flour")'
    LISTS = '("about 2 onions", ["Onions 2", "Salt 1"])'

    def found(self, text, path=TEST):
        return check.untyped_table_problems(path, text)

    def test_ten_rows_of_four_parts_with_a_number_need_a_type(self):
        self.assertEqual(self.found(table(self.MIXED, 9)), [])
        problems = self.found(table(self.MIXED, 10))
        self.assertEqual(len(problems), 1)
        self.assertTrue(problems[0].startswith(f"{TEST}:2 untyped-test-table"), problems[0])
        self.assertIn("10 rows", problems[0])

    def test_fifteen_rows_holding_lists_need_a_type(self):
        self.assertEqual(self.found(table(self.LISTS, 14)), [])
        self.assertEqual(len(self.found(table(self.LISTS, 15))), 1)

    def test_one_row_with_a_list_or_a_number_is_enough(self):
        rows = ['("a", "b", "c", "d")'] * 9 + ['("a", .5, "c", "d")']
        self.assertEqual(len(self.found("@Test(arguments: [" + ", ".join(rows) + "]) func f() {}")), 1)
        rows = ['("a", none)'] * 14 + ['("a", [])']
        self.assertEqual(len(self.found("@Test(arguments: [" + ", ".join(rows) + "]) func f() {}")), 1)

    def test_a_typed_table_passes(self):
        self.assertEqual(self.found(table(self.LISTS, 40, " as [(String, [String])]")), [])
        self.assertEqual(self.found('static let rows: [(String, [String])] = [' + ", ".join([self.LISTS] * 40)
                                    + ']\n@Test("t", arguments: rows) func f() {}'), [])

    def test_shapes_xcode_reads_pass(self):
        self.assertEqual(self.found(table('("a", "b", "c", "d")', 40)), [])   # one type throughout
        self.assertEqual(self.found(table('("a", 1, "c")', 40)), [])          # three parts
        self.assertEqual(self.found(table('"a, b, 1"', 40)), [])              # not rows
        self.assertEqual(self.found(table('("a", item2, "c", "d")', 40)), []) # a digit in a name isn't a number

    def test_only_unit_tests_are_read(self):
        self.assertEqual(self.found(table(self.LISTS, 40), APP), [])

    def test_text_in_strings_and_comments_does_not_count(self):
        row = '("a", "b, [c], 5, (d)")'
        rows = "\n".join([f'{row}, // , ["x"], 5, ("c"'] * 40)
        self.assertEqual(self.found(f"@Test(arguments: [\n{rows}\n]) func f() {{}}"), [])

    def test_brackets_in_strings_and_comments_hide_nothing(self):
        rows = "\n".join(['("a ) ] [", ["b ("]), // ) ]'] * 15)
        self.assertEqual(len(self.found(f"@Test(arguments: [\n{rows}\n]) func f() {{}}")), 1)

    def test_labelled_rows_and_a_negative_number_count(self):
        self.assertEqual(len(self.found(table('(line: "a", qty: 1, unit: "g", name: "b")', 10))), 1)
        self.assertEqual(len(self.found(table('(line: "a", foods: ["b"])', 15))), 1)
        self.assertEqual(len(self.found(table('("a", -1, "g", "b")', 10))), 1)

    def test_a_zipped_list_is_read(self):
        lists = ", ".join([self.LISTS] * 15)
        self.assertEqual(len(self.found(f'@Test("t", arguments: zip([{lists}], names)) func f() {{}}')), 1)

    def test_a_row_of_another_length_hides_nothing(self):
        rows = ", ".join([self.MIXED] * 9 + ['("a", "b")'])
        self.assertEqual(len(self.found(f"@Test(arguments: [{rows}]) func f() {{}}")), 1)

    def test_every_table_in_a_file_is_reported(self):
        self.assertEqual(len(self.found(table(self.LISTS, 15) * 2)), 2)

    def test_the_script_fails_on_a_table_in_the_repo(self):
        out = io.StringIO()
        with mock.patch.object(check, "LIST_ROWS", 1), redirect_stdout(out):
            self.assertEqual(check.main(), 1)
        self.assertIn("untyped-test-table", out.getvalue())

    def test_the_second_list_is_read_too(self):
        lists = ", ".join([self.LISTS] * 15)
        self.assertEqual(len(self.found(f'@Test("t", arguments: [1, 2], [{lists}]) func f() {{}}')), 1)


if __name__ == "__main__":
    unittest.main()
