#!/usr/bin/env python3
"""Check that links between the project's documents lead somewhere.

Covers relative links in Markdown files, including the heading after a #. Links
to other sites are not opened, so the result does not depend on the network.
"""

import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LINK = re.compile(r"!?\[[^\]]*\]\(([^)\s]+)\)")
CODE = re.compile(r"^```.*?^```|`[^`\n]*`", re.MULTILINE | re.DOTALL)
HEADING = re.compile(r"^#+ +(.*?) *$", re.MULTILINE)


def anchors(text):
    """Return the anchors that GitHub creates for the headings of a document."""
    found = set()
    for heading in HEADING.findall(re.sub(r"^```.*?^```", "", text, flags=re.M | re.S)):
        plain = re.sub(r"\[([^\]]*)\]\([^)]*\)", r"\1", heading).lower()
        slug = re.sub(r"[^\w\- ]", "", plain).replace(" ", "-")
        anchor, repeat = slug, 0
        while anchor in found:
            repeat += 1
            anchor = f"{slug}-{repeat}"
        found.add(anchor)
    return found


def broken_links(document):
    """Yield (link, problem) for each relative link that does not work."""
    text = document.read_text()
    for link in LINK.findall(CODE.sub("", text)):
        # The paths above the repository are pages of the GitHub project, such as its workflows.
        if re.match(r"[a-z]+:", link) or link.startswith("../../actions/"):
            continue
        path, _, anchor = link.partition("#")
        target = (document.parent / path).resolve() if path else document
        if not target.exists():
            yield link, "no such file"
        elif anchor and target.suffix == ".md" and anchor not in anchors(target.read_text()):
            yield link, "no such heading"


def main():
    listing = subprocess.run(
        ["git", "ls-files", "*.md"], cwd=ROOT, capture_output=True, text=True, check=True
    )
    documents = [ROOT / name for name in listing.stdout.splitlines()]
    problems = 0
    for document in documents:
        for link, problem in broken_links(document):
            print(f"{document.relative_to(ROOT)}: {link}: {problem}", file=sys.stderr)
            problems += 1
    print(f"{len(documents)} documents, {problems} broken links")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
