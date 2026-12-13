#!/usr/bin/env bash
# Deterministically derive paper/main-anon.tex (double-blind copy) from paper/main.tex.
# Usage: paper/make-anon.sh [build]   ("build" also runs pdflatex/bibtex/pdflatex/pdflatex)
set -euo pipefail
cd "$(dirname "$0")"

python3 - <<'PY'
import re, sys
src = open("main.tex", encoding="utf-8").read()
out = []
skip_author_contrib = False
for line in src.split("\n"):
    # author contributions are withheld for double blind review
    if line.lstrip().startswith(r"\section*{Author Contributions}"):
        out.append(line)
        out.append("Withheld for double blind review.")
        skip_author_contrib = True
        continue
    if skip_author_contrib:
        if line.lstrip().startswith(r"\section") or line.lstrip().startswith(r"\bibliographystyle") or line.lstrip().startswith(r"\end{document}"):
            skip_author_contrib = False
        else:
            continue
    # author block: no name, affiliation or email
    if line.lstrip().startswith(r"\author{"):
        line = r"\author{}"
    # drop acknowledgements / funding lines
    if re.match(r"\s*\\(section\*?|IEEEPARstart)?\{?\s*Acknowledg", line, re.I) or re.match(r"\s*\\thanks", line):
        continue
    out.append(line)
t = "\n".join(out)
# self-identifying repo / package names and URLs
t = re.sub(r"\\footnote\{\\url\{https?://github\.com/mzf11125[^\}]*\}\}", r"\\footnote{Repository link withheld for double blind review.}", t)
t = re.sub(r"https?://github\.com/mzf11125[^\s}\\]*", "[anonymized repository]", t)
t = t.replace("@geotrace/zk", "[anonymized package]")
t = re.sub(r"(?i)sawitai[-_ ]?geotrace|geotrace", "[anonymized]", t)
t = re.sub(r"0x(?:[0-9a-fA-F]|\\allowbreak\s*){40}", "[anonymized Sepolia address]", t)
open("main-anon.tex", "w", encoding="utf-8").write(t)
PY

# fail if identifying strings survive in the generated source
if grep -n -i -E "zidan|fatonie|binus|mzf11125|sawitai|geotrace|gunawan|alexander|agung|aagung" main-anon.tex || grep -n -E "0x[0-9a-fA-F]{40}" main-anon.tex; then
  echo "make-anon: identifying string left in main-anon.tex" >&2; exit 1
fi
echo "wrote main-anon.tex"

if [ "${1:-}" = "build" ]; then
  pdflatex -interaction=nonstopmode -halt-on-error main-anon.tex >/dev/null
  bibtex main-anon >/dev/null
  pdflatex -interaction=nonstopmode -halt-on-error main-anon.tex >/dev/null
  pdflatex -interaction=nonstopmode -halt-on-error main-anon.tex >/dev/null
  echo "built main-anon.pdf"
fi
