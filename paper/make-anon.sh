#!/usr/bin/env bash
# Deterministically derive paper/main-anon.tex (double-blind copy) from paper/main.tex.
# Usage: paper/make-anon.sh [build]   ("build" also runs pdflatex/bibtex/pdflatex/pdflatex)
set -euo pipefail
cd "$(dirname "$0")"

python3 - <<'PY'
import re, sys
src = open("main.tex", encoding="utf-8").read()
out = []
for line in src.split("\n"):
    # author block: no name, affiliation or email
    if line.lstrip().startswith(r"\author{"):
        line = r"\author{\IEEEauthorblockN{Anonymous Author(s)}}"
    # drop acknowledgements / funding lines
    if re.match(r"\s*\\(section\*?|IEEEPARstart)?\{?\s*Acknowledg", line, re.I) or re.match(r"\s*\\thanks", line):
        continue
    out.append(line)
t = "\n".join(out)
# cite the companion verifier in the third person for blind review
t = t.replace("our companion verifier~\\cite{companion2026geospatial}", "the verifier of~\\cite{companion2026geospatial}")
t = t.replace("our companion verifier \\cite{companion2026geospatial}", "the verifier of \\cite{companion2026geospatial}")
t = t.replace("\\bibliography{refs-A}", "\\bibliography{refs-A-anon}")
# self-identifying repo / package names and URLs
t = re.sub(r"https?://github\.com/mzf11125[^\s}\\]*", "[anonymized repository]", t)
t = t.replace("@geotrace/zk", "[anonymized package]")
t = re.sub(r"(?i)sawitai[-_ ]?geotrace|geotrace", "[anonymized]", t)
open("main-anon.tex", "w", encoding="utf-8").write(t)

bib = open("refs-A.bib", encoding="utf-8").read()
bib = re.sub(
    r"(@unpublished\{companion2026geospatial,\s*\n\s*author\s*=\s*\{)[^}]*(\})",
    r"\1Anonymous\2",
    bib,
)
open("refs-A-anon.bib", "w", encoding="utf-8").write(bib)
PY

# fail if identifying strings survive in the generated source
if grep -n -i -E "zidan|fatonie|binus|mzf11125|sawitai|geotrace" main-anon.tex; then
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
