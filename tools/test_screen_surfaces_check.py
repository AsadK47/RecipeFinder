"""Tests for tools/screen-surfaces-check.py. Run from the repo root: python3 -m unittest tools/test_screen_surfaces_check.py"""
import importlib.util, io, os, unittest
from contextlib import redirect_stdout

_spec = importlib.util.spec_from_file_location(
    "screen_surfaces_check", os.path.join(os.path.dirname(os.path.abspath(__file__)), "screen-surfaces-check.py"))
check = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(check)

P = "RecipeFinder/Views/X.swift"


def rules(text, allowed=frozenset()):
    return [p.split(" ")[1] for p in check.problems_in(P, text, allowed)]


class ScreenSurfacesCheckTests(unittest.TestCase):
    def test_committed_views_pass(self):
        out = io.StringIO()
        with redirect_stdout(out):
            code = check.main()
        self.assertEqual(code, 0, out.getvalue())

    def test_theme_surfaces_pass(self):
        text = "ZStack {\n  AppBackground()\n  Text(\"Hi\").padding().appCard()\n  Image(\"x\").appCard(in: Circle())\n}"
        self.assertEqual(rules(text), [])

    def test_planted_material_fails(self):
        self.assertEqual(rules('.background(.ultraThinMaterial, in: Capsule())'), ["material"])
        self.assertEqual(rules('.background(Circle().fill(.regularMaterial))'), ["material"])
        self.assertEqual(rules('RoundedRectangle(cornerRadius: 16)\n    .fill(.thickMaterial)'), ["material"])
        self.assertEqual(rules('.background(Material.ultraThinMaterial)'), ["material"])
        self.assertEqual(rules('.background(Material.regular)'), ["material"])
        self.assertEqual(rules('.background(.bar)'), ["material"])
        self.assertEqual(rules('.glassEffect()'), ["material"])

    def test_planted_system_background_fails(self):
        self.assertEqual(rules('.background(Color(.systemBackground))'), ["system-background"])
        self.assertEqual(rules('.background(Color(uiColor: .secondarySystemGroupedBackground))'), ["system-background"])
        self.assertEqual(rules('.fill(Color(UIColor.tertiarySystemBackground))'), ["system-background"])
        self.assertEqual(rules('.background(Color(.systemGray6))'), ["system-background"])

    def test_planted_backdrop_fails(self):
        self.assertEqual(rules('ZStack {\n  Color.black.ignoresSafeArea()'), ["backdrop"])
        self.assertEqual(rules('Color(.white).opacity(0.9).ignoresSafeArea()'), ["backdrop"])
        self.assertEqual(rules('Color.black.opacity(0.4)\n    .ignoresSafeArea()'), [])  # chain split over lines: out of reach
        self.assertEqual(rules('PhotoPicker().ignoresSafeArea()'), [])

    def test_comments_and_strings_are_not_code(self):
        self.assertEqual(rules('Text("x") // was .ultraThinMaterial'), [])
        self.assertEqual(rules('/* old:\n .background(.ultraThinMaterial)\n*/ Text("x")'), [])
        self.assertEqual(rules('Text("see https://example.com") .background(.thinMaterial)'), ["material"])
        self.assertEqual(rules('Text("/*")\n.background(.thinMaterial)'), ["material"])

    def test_allowlist_skips_only_its_rule(self):
        text = 'Color.black.ignoresSafeArea()\n.background(.ultraThinMaterial)'
        self.assertEqual(rules(text, {(P, "backdrop")}), ["material"])

    def test_allowlist_records_what_it_excused(self):
        used = set()
        check.problems_in(P, 'Color.black.ignoresSafeArea()', {(P, "backdrop"), (P, "material")}, used)
        self.assertEqual(used, {(P, "backdrop")})

    def test_allowlist_needs_a_known_rule_and_reason(self):
        allowed, errors = check.load_allowlist(
            "# comment\n\nA.swift backdrop — photo viewer\nB.swift backdrop\nC.swift colour — nope\n")
        self.assertEqual(allowed, {("A.swift", "backdrop")})
        self.assertEqual(len(errors), 2)

    def test_problem_names_file_and_line(self):
        self.assertEqual(check.problems_in(P, "Text(\"a\")\n.background(.ultraThinMaterial)"),
                         [f"{P}:2 material — hand-drawn Material surface — use .appCard() / .appCard(in:)"])


if __name__ == "__main__":
    unittest.main()
