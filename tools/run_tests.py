"""Mirror the single-line Lua commands in the Test workflow on Windows."""
import os
from pathlib import Path
import re
import sys

from lupa.lua51 import LuaRuntime


def main():
    os.chdir(Path(__file__).resolve().parents[1])
    workflow = Path(".github/workflows/test.yml").read_text(encoding="utf-8")
    syntax = re.findall(r"(?m)^ +run: luac5\.1 -p (.+)$", workflow)
    tests = re.findall(r"(?m)^ +run: lua5\.1 (tests/[\w.-]+\.lua) *$", workflow)
    suites = sorted(path.as_posix() for path in Path("tests").glob("*.lua"))
    files = sorted(path.name for path in Path(".").glob("*.lua")) + suites
    if not tests or sorted(tests) != suites or len(syntax) != 1 or sorted(syntax[0].split()) != files:
        sys.exit("Check test.yml against *.lua and tests/*.lua. Refusing a partial run.")

    compile_file = LuaRuntime(encoding=None).eval(b"function(path) assert(loadfile(path)) end")
    for path in files:
        compile_file(path.encode())
    for test in tests:
        print("Running", test, flush=True)
        LuaRuntime(encoding=None).eval(b"dofile")(test.encode())
    print(f"PASS: {len(files)} syntax checks and {len(tests)} Lua suites.")


if __name__ == "__main__":
    main()
