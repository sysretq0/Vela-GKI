#!/usr/bin/env python3
"""Static hygiene checks for patches/<version>/series and its patches.

Catches issues the apply-based build gate cannot see:
  * added lines with trailing whitespace (docs promise whitespace-error-all)
  * the same new file created by more than one patch
  * a Makefile/Kbuild in one patch building an object whose source is added
    by a different patch (cross-patch split/dependency mistake)
  * a patch using a manual __GENKSYMS__ guard without a documented
    'GENKSYMS-USE:' rationale in its .msg (KABI masking must be deliberate)

Usage: check-patch-hygiene.py [version ...]   (default: every patches/*/series)
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PATCHES_ROOT = os.path.join(ROOT, "patches")

GUARD_RE = re.compile(r"^\+#\s*(?:if|ifdef|ifndef)\b.*__GENKSYMS__")
OBJ_RE = re.compile(r"(?:^|[^A-Za-z0-9_./-])([A-Za-z0-9_.-]+)\.o\b")


def parse_patch(path):
    """Yield (file_path, section_lines, is_new_file) for each diff section."""
    lines = open(path, encoding="utf-8", errors="replace").read().splitlines(True)
    cur = None
    out = []
    for line in lines:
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


def check_version(version):
    patch_dir = os.path.join(PATCHES_ROOT, version)
    series = os.path.join(patch_dir, "series")
    if not os.path.isfile(series):
        return ["%s: missing series file" % version], 0, 0

    entries = []
    for line in open(series, encoding="utf-8"):
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        entries.append(line.split()[0])

    errors = []
    new_files = {}       # path -> patch
    obj_refs = {}        # patch -> set of object stems from Makefiles
    guard_patches = []

    for pf in entries:
        patch_path = os.path.join(patch_dir, pf)
        msg_path = os.path.splitext(patch_path)[0] + ".msg"
        if not os.path.isfile(patch_path):
            errors.append("%s: patch file missing" % pf)
            continue
        if not os.path.isfile(msg_path):
            errors.append("%s: .msg notes missing" % pf)
            msg = ""
        else:
            msg = open(msg_path, encoding="utf-8", errors="replace").read()
        sections = parse_patch(patch_path)
        has_guard = False

        for lineno, line in enumerate(open(patch_path, encoding="utf-8", errors="replace"), 1):
            if line.startswith("+") and not line.startswith("+++"):
                body = line[1:].rstrip("\n")
                if body.endswith((" ", "\t")):
                    errors.append(
                        "%s: %s:%d: added line has trailing whitespace"
                        % (version, pf, lineno)
                    )
                lead = re.match(r"\+([ \t]+)", line)
                if lead and " \t" in lead.group(1):
                    errors.append(
                        "%s: %s:%d: space before tab in added-line indent"
                        % (version, pf, lineno)
                    )
            if GUARD_RE.match(line):
                has_guard = True

        for sec in sections:
            if sec["new"]:
                prev = new_files.get(sec["path"])
                if prev and prev != pf:
                    errors.append(
                        "%s: %s creates %s, which %s also creates"
                        % (version, pf, sec["path"], prev)
                    )
                new_files[sec["path"]] = pf
                added = [l for l in sec["lines"]
                         if l.startswith("+") and not l.startswith("+++")]
                if added and added[-1].rstrip("\n") == "+":
                    errors.append(
                        "%s: %s: new file %s ends with a blank line"
                        % (version, pf, sec["path"])
                    )

            base = os.path.basename(sec["path"])
            if base in ("Makefile", "Kbuild") or base.endswith((".mk", ".mak")):
                for line in sec["lines"]:
                    if not line.startswith("+") or line.startswith("+++"):
                        continue
                    # Only check list additions; redefining an existing
                    # foo-y := ... line mentions existing objects and is not
                    # evidence of a cross-patch source split.
                    if "+=" not in line:
                        continue
                    for m in OBJ_RE.finditer(line[1:]):
                        obj_refs.setdefault(pf, set()).add(m.group(1))

        if has_guard:
            guard_patches.append(pf)
            if not re.search(r"^GENKSYMS-USE:\s*\S", msg, re.M):
                errors.append(
                    "%s: %s: uses a manual __GENKSYMS__ guard but %s has no "
                    "'GENKSYMS-USE:' rationale"
                    % (version, pf, os.path.basename(msg_path))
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
                        "%s: %s builds %s.o but %s is added by %s"
                        % (version, pf, stem, src_path, src_patch)
                    )

    if guard_patches:
        print("GENKSYMS-USE documented patches (%s): %s"
              % (version, ", ".join(guard_patches)))
    return errors, len(entries), len(new_files)


def main():
    if len(sys.argv) > 1:
        versions = sys.argv[1:]
    else:
        versions = sorted(
            d for d in os.listdir(PATCHES_ROOT)
            if os.path.isfile(os.path.join(PATCHES_ROOT, d, "series"))
        )

    failed = False
    for version in versions:
        errors, n_entries, n_new = check_version(version)
        if errors:
            failed = True
            for err in errors:
                print("HYGIENE ERROR: " + err, file=sys.stderr)
            print("patch hygiene FAILED for %s (%d error(s))" % (version, len(errors)),
                  file=sys.stderr)
        else:
            print("patch hygiene OK (%s: %d patches, %d new files)"
                  % (version, n_entries, n_new))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
