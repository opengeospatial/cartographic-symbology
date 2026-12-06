"""Build the CartoSym-CSS parser from the grammar files and parse every example.

Usage: python .github/scripts/parse_cscss_examples.py

The parser is generated from the grammar files of 1-core/schemas into a
temporary directory; the files of the repository are not touched.

Needs Java, the `antlr4` command (package antlr4-tools) and the ANTLR Python
runtime, whose version is the one used to generate the parser. Exits with 1 if
ANTLR reports an error or a warning, or if a .cscss file has a syntax error.
"""

from __future__ import annotations

import importlib.util
import subprocess
import sys
import tempfile
from importlib.metadata import version
from pathlib import Path
from types import ModuleType

from antlr4 import CommonTokenStream, FileStream
from antlr4.error.ErrorListener import ErrorListener

ROOT = Path(__file__).resolve().parents[2]
SCHEMAS = ROOT / "1-core" / "schemas"
EXAMPLES = ROOT / "1-core" / "examples"
LEXER = "CartoSymCSSLexer"
PARSER = "CartoSymCSSParser"
START_RULE = "styleSheet"


class SyntaxErrors(ErrorListener):
    """Collects the syntax errors reported by the lexer and the parser."""

    def __init__(self) -> None:
        super().__init__()
        self.messages: list[str] = []

    def syntaxError(  # noqa: N802, PLR0913, PLR0917 - signature defined by ANTLR
        self,
        recognizer,
        offendingSymbol,  # noqa: N803
        line,
        column,
        msg,
        e,
    ) -> None:
        self.messages.append(f"{line}:{column} {msg}")


def generate(out: Path) -> None:
    """Generate the Python lexer and parser into `out`, the lexer first.

    The parser grammar reads the lexer's token vocabulary (`tokenVocab`),
    which `-lib out` lets ANTLR find.
    """
    command = [
        "antlr4",
        "-v",
        version("antlr4-python3-runtime"),
        "-Dlanguage=Python3",
        "-o",
        str(out),
        "-lib",
        str(out),
    ]
    for grammar in (LEXER, PARSER):
        result = subprocess.run(
            [*command, f"{grammar}.g4"],
            cwd=SCHEMAS,
            capture_output=True,
            text=True,
            encoding="utf-8",
            check=False,
        )
        output = (result.stdout + result.stderr).strip()
        if result.returncode != 0 or "error(" in output or "warning(" in output:
            raise SystemExit(f"ANTLR on {grammar}.g4:\n{output}")


def load(out: Path, name: str) -> ModuleType:
    """Import the generated module `name` from `out`."""
    spec = importlib.util.spec_from_file_location(name, out / f"{name}.py")
    if spec is None or spec.loader is None:
        raise SystemExit(f"ANTLR did not generate {name}.py")
    module = importlib.util.module_from_spec(spec)
    sys.modules[name] = module  # the parser module imports the lexer's
    spec.loader.exec_module(module)
    return module


def syntax_errors(path: Path, lexer_class: type, parser_class: type) -> list[str]:
    """Parse one style sheet and return its syntax errors."""
    errors = SyntaxErrors()
    lexer = lexer_class(FileStream(str(path), encoding="utf-8"))
    lexer.removeErrorListeners()
    lexer.addErrorListener(errors)
    parser = parser_class(CommonTokenStream(lexer))
    parser.removeErrorListeners()
    parser.addErrorListener(errors)
    getattr(parser, START_RULE)()
    return errors.messages


def main() -> int:
    with tempfile.TemporaryDirectory() as tmp:
        out = Path(tmp)
        generate(out)
        lexer_class = getattr(load(out, LEXER), LEXER)
        parser_class = getattr(load(out, PARSER), PARSER)

        files = sorted(EXAMPLES.rglob("*.cscss"))
        failed = 0
        for path in files:
            if messages := syntax_errors(path, lexer_class, parser_class):
                failed += 1
                print(f"{path.relative_to(ROOT)}: {messages[0]}", file=sys.stderr)
        print(f"{len(files)} .cscss files, {failed} with syntax errors")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
