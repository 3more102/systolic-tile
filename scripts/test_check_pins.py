"""Exercise the board-check CLI with real constraint files and missing pins."""
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]


class PinCoverage(unittest.TestCase):
    def run_case(self, board, edits=()):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            target = root / "scripts/check_pins.py"
            target.parent.mkdir()
            shutil.copyfile(ROOT / "scripts/check_pins.py", target)
            shutil.copytree(ROOT / "syn", root / "syn")
            for file, prefix, replacement in edits:
                src = root / file
                rows = src.read_text().splitlines()
                matching = [i for i,line in enumerate(rows) if line.startswith(prefix[0]) and
                            line.endswith(prefix[1])]
                self.assertEqual(len(matching), 1, prefix)
                i = matching[0]
                rows[i] = replacement(rows[i])
                src.write_text("\n".join(rows)+"\n")
            return subprocess.run([sys.executable,str(target),board], cwd=root, capture_output=True, text=True)

    def test_committed_board_tables_pass_without_unused_reference_pins(self):
        for board in ("de10","zybo"):
            with self.subTest(board=board):
                r = self.run_case(board)
                self.assertEqual(r.returncode, 0, r.stdout+r.stderr)
                self.assertIn("all match", r.stdout)

    def test_commenting_out_each_board_clock_fails_even_with_other_assignments(self):
        for board,path,cmd,end,port in (
                ("de10","syn/quartus/build_de10.tcl","set_location_assignment","CLOCK_50","CLOCK_50"),
                ("zybo","syn/vivado/zybo_z7_10.xdc","set_property -dict","{ sysclk }]","sysclk")):
            with self.subTest(board=board):
                r = self.run_case(board, [(path,(cmd,end),lambda line: "# " + line)])
                self.assertEqual(r.returncode,1,r.stdout+r.stderr)
                self.assertIn(f"{port}: missing required assignment",r.stdout)

    def test_known_unused_board_alias_cannot_stand_in_for_actual_wrapper_port(self):
        r=self.run_case("zybo",[("syn/vivado/zybo_z7_10.xdc",
                                ("set_property -dict","{ sw0 }]"),
                                lambda line: line.replace("{ sw0 }","{ sw[0] }"))])
        self.assertEqual(r.returncode,1,r.stdout+r.stderr)
        self.assertIn("sw0: missing required assignment",r.stdout)


if __name__ == "__main__":
    unittest.main()
