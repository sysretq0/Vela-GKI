#!/usr/bin/env python3
"""Static hygiene checks for patches/series and its patches.

Catches issues the apply-based build gate cannot see:
  * added lines with trailing whitespace (docs promise whitespace-error-all)
  * the same new file created by more than one patch
  * a Makefile/Kbuild in one patch building an object whose source is added
    by a different patch (cross-patch split/dependency mistake)
  * a patch using a manual __GENKSYMS__ guard without a documented
    'GENKSYMS-USE:' rationale in its .msg (KABI masking must be deliberate)
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PATCH_DIR = os.path.join(ROOT, "patches")
SERIES = os.path.join(PATCH_DIR, "series")

GUARD_RE = re.compile(r"^\+#\s*(?:if|ifdef|ifndef)\b.*__GENKSYMS__")
OBJ_RE = re.compile(r"(?:^|[^A-Za-z0-9_./-])([A-Za-z0-9_.-]+)\.o\b")


def parse_patch(path):
    """Yield (file_path, section_lines, is_new_file) for each diff section."""
    lines = open(path, encoding="utf-8", errors="replace").read().splitlines(True)
    cur = None
    out = []
    for i, line in enumerate(lines):
        if line.startswith("diff --git "):
            if cur is not None:
                out.append(cur)
            m = re.match(r"diff --git a/(\S+) b/(\S+)", line)
            if not m:
                cur = {"path": "?", "lines": [], "new": False}
            else:
                cur = {"path": m.group(2), "lines": [], "new": False}
        elif cur is not None:
            cur["lines"].append(line)
            if line.startswith("new file mode"):
                cur["new"] = True
    if cur is not None:
        out.append(cur)
    return out


def main():
    entries = []
    for line in open(SERIES, encoding="utf-8"):
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        pf = line.split()[0]
        entries.append(pf)

    errors = []
    new_files = {}       # path -> patch
    obj_refs = {}        # patch -> set of object stems from Makefiles
    guard_patches = []

    for pf in entries:
        patch_path = os.path.join(PATCH_DIR, pf)
        msg_path = os.path.splitext(patch_path)[0] + ".msg"
        msg = open(msg_path, encoding="utf-8", errors="replace").read()
        sections = parse_patch(patch_path)
        has_guard = False

        for lineno, line in enumerate(open(patch_path, encoding="utf-8", errors="replace"), 1):
            if line.startswith("+") and not line.startswith("+++"):
                body = line[1:].rstrip("\n")
                if body.endswith((" ", "\t")):
                    errors.append(
                        "%s:%d: added line has trailing whitespace" % (pf, lineno)
                    )
                lead = re.match(r"\+([ \t]+)", line)
                if lead and " \t" in lead.group(1):
                    errors.append(
                        "%s:%d: space before tab in added-line indent"
                        % (pf, lineno)
                    )
            if GUARD_RE.match(line):
                has_guard = True

        for sec in sections:
            if sec["new"]:
                prev = new_files.get(sec["path"])
                if prev and prev != pf:
                    errors.append(
                        "%s: creates %s, which %s also creates" % (pf, sec["path"], prev)
                    )
                new_files[sec["path"]] = pf
                added = [l for l in sec["lines"]
                         if l.startswith("+") and not l.startswith("+++")]
                if added and added[-1].rstrip("\n") == "+":
                    errors.append(
                        "%s: new file %s ends with a blank line" % (pf, sec["path"])
                    )

            base = os.path.basename(sec["path"])
            if base in ("Makefile", "Kbuild") or base.endswith((".mk", ".mak")):
                for line in sec["lines"]:
                    if not line.startswith("+") or line.startswith("+++"):
                        continue
                    for m in OBJ_RE.finditer(line[1:]):
                        obj_refs.setdefault(pf, set()).add(m.group(1))

        if has_guard:
            guard_patches.append(pf)
            if not re.search(r"^GENKSYMS-USE:\s*\S", msg, re.M):
                errors.append(
                    "%s: uses a manual __GENKSYMS__ guard but %s has no "
                    "'GENKSYMS-USE:' rationale" % (pf, os.path.basename(msg_path))
                )

    # A Makefile object built from a source file that another patch creates is
    # almost always a patch-splitting mistake (the series order hides it).
    new_sources = {}
    for path, pf in new_files.items():
        if path.endswith((".c", ".S")):
            new_sources[os.path.splitext(os.path.basename(path))[0]] = (path, pf)
    for pf, stems in obj_refs.items():
        for stem in sorted(stems):
            if stem in new_sources:
                src_path, src_patch = new_sources[stem]
                if src_patch != pf:
                    errors.append(
                        "%s: builds %s.o but %s is added by %s"
                        % (pf, stem, src_path, src_patch)
                    )

    if guard_patches:
        print("GENKSYMS-USE documented patches: %s" % ", ".join(guard_patches))

    if errors:
        for err in errors:
            print("HYGIENE ERROR: " + err, file=sys.stderr)
        print("patch hygiene FAILED (%d error(s))" % len(errors), file=sys.stderr)
        return 1

    print("patch hygiene OK (%d patches, %d new files)" % (len(entries), len(new_files)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
