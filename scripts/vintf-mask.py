#!/usr/bin/env python3
"""Compute kernel configs that must be hidden from VINTF for a Vela version.

VINTF compatibility matrices are generated from the upstream AOSP
kernel/configs repository (android-base.config and android-base-conditional.xml
under each <letter>/android-<series>/ directory). Some options that Vela
enables for Droidspaces/netfilter support are required to be disabled there.

This script fetches the current upstream requirement files (including release
branches newer than main), intersects the required-disabled set with the
options enabled by the version's Kconfig fragments, and emits the mask list
consumed by the in-kernel /proc/config.gz sanitizer.

Run by bootstrap-gki.sh to generate common/kernel/vela-vintf-mask.list, and by
CI to surface mask changes/conflicts without doing a full kernel build.
"""

import argparse
import json
import os
import re
import sys
import tarfile
import urllib.parse
import urllib.request
import xml.etree.ElementTree as ET

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GSRC = "https://android.googlesource.com/kernel/configs"
REFS_URL = GSRC + "/+refs?format=JSON"

CFG_LINE_RE = re.compile(r"^(CONFIG_[A-Za-z0-9_]+)=(.*)$")
CFG_NOTSET_RE = re.compile(r"^#\s*(CONFIG_[A-Za-z0-9_]+) is not set\s*$")
CFG_KEY_RE = re.compile(r"^CONFIG_[A-Za-z0-9_]+$")
VERSION_RE = re.compile(r"^android(\d+)(?:-qpr(\d+))?-release$")


def parse_version(version):
    path = os.path.join(ROOT, "versions", version + ".conf")
    if not os.path.isfile(path):
        raise RuntimeError("unknown version %r (missing %s)" % (version, path))
    conf = open(path, encoding="utf-8").read()
    m = re.search(r"^KERNEL_SERIES=([^\s#]+)", conf, re.M)
    if not m:
        raise RuntimeError("%s: KERNEL_SERIES not found" % path)
    series = m.group(1)
    m = re.search(r'^FRAGMENTS="([^"]*)"', conf, re.M)
    if not m:
        raise RuntimeError("%s: FRAGMENTS not found" % path)
    fragments = [
        os.path.join(ROOT, "fragments", version, name) for name in m.group(1).split()
    ]
    for frag in fragments:
        if not os.path.isfile(frag):
            raise RuntimeError("missing fragment %s" % frag)
    return series, fragments


def load_refs():
    with urllib.request.urlopen(REFS_URL, timeout=60) as resp:
        text = resp.read().decode("utf-8")
    payload = json.loads(text[text.find("\n") + 1 :])
    heads = [k[len("refs/heads/") :] for k in payload if k.startswith("refs/heads/")]
    refs = ["main"]
    releases = []
    qprs = []
    for name in heads:
        m = VERSION_RE.match(name)
        if not m:
            continue
        major = int(m.group(1))
        if major < 12:
            continue
        if m.group(2) is None:
            releases.append((major, name))
        else:
            qprs.append((major, int(m.group(2)), name))
    if releases:
        refs.append(max(releases)[1])
    if qprs:
        refs.append(max(qprs)[2])
    # Keep order stable and remove duplicates.
    return list(dict.fromkeys(refs))


def fetch_requirements(series, refs):
    """Return (required_n, required_y) with source labels per config."""
    req_n = {}
    req_y = {}
    for ref in refs:
        url = "%s/+archive/refs/heads/%s.tar.gz" % (
            GSRC,
            urllib.parse.quote(ref, safe=""),
        )
        req = urllib.request.Request(url, headers={"User-Agent": "vela-gki-vintf-mask"})
        with urllib.request.urlopen(req, timeout=120) as resp:
            with tarfile.open(fileobj=resp, mode="r|gz") as tar:
                for member in tar:
                    parts = member.name.split("/")
                    if len(parts) != 3 or parts[1] != "android-" + series:
                        continue
                    if parts[2] not in (
                        "android-base.config",
                        "android-base-conditional.xml",
                    ):
                        continue
                    fh = tar.extractfile(member)
                    if fh is None:
                        continue
                    text = fh.read().decode("utf-8", errors="replace")
                    source = "%s/%s" % (ref, member.name)
                    if parts[2] == "android-base.config":
                        parse_base_config(text, source, req_n, req_y)
                    else:
                        parse_conditional_xml(text, source, req_n, req_y)
    return req_n, req_y


def parse_base_config(text, source, req_n, req_y):
    for line in text.splitlines():
        line = line.strip()
        m = CFG_NOTSET_RE.match(line)
        if m:
            req_n.setdefault(m.group(1), set()).add(source)
            continue
        m = CFG_LINE_RE.match(line)
        if not m:
            continue
        key, value = m.group(1), m.group(2).strip()
        if value in ("y", "m"):
            req_y.setdefault(key, set()).add(source)
        elif value == "n":
            req_n.setdefault(key, set()).add(source)


def parse_conditional_xml(text, source, req_n, req_y):
    if not text.strip():
        return
    try:
        root = ET.fromstring("<root>" + text + "</root>")
    except ET.ParseError as exc:
        raise RuntimeError("%s: bad XML: %s" % (source, exc))
    parent = {}
    for elem in root.iter():
        for child in elem:
            parent[child] = elem
    for cfg in root.iter("config"):
        # Configs under <conditions> describe when a group applies, not a
        # requirement themselves.
        if parent.get(cfg) is not None and parent[cfg].tag == "conditions":
            continue
        key = cfg.findtext("key")
        val_elem = cfg.find("value")
        if not key or val_elem is None:
            continue
        key = key.strip()
        value = (val_elem.text or "").strip()
        typ = val_elem.get("type", "bool")
        if typ not in ("bool", "tristate"):
            continue
        if value == "n":
            req_n.setdefault(key, set()).add(source)
        elif value in ("y", "m"):
            req_y.setdefault(key, set()).add(source)


def parse_fragments(paths):
    cfg = {}
    for path in paths:
        for raw in open(path, encoding="utf-8"):
            line = raw.strip()
            if not line:
                continue
            m = CFG_NOTSET_RE.match(line)
            if m:
                cfg[m.group(1)] = "n"
                continue
            m = CFG_LINE_RE.match(line)
            if m:
                cfg[m.group(1)] = m.group(2).strip()
    return cfg


def compute(version, refs=None):
    series, fragments = parse_version(version)
    frag_cfg = parse_fragments(fragments)
    if refs is None:
        refs = load_refs()
    req_n, req_y = fetch_requirements(series, refs)

    conflicts = sorted(
        key
        for key, value in frag_cfg.items()
        if value != "n" and key in req_n and key in req_y
    )
    if conflicts:
        for key in conflicts:
            print(
                "ERROR: %s %s=%s is required both n and y upstream:"
                % (version, key, frag_cfg[key]),
                file=sys.stderr,
            )
            print("  n: " + ", ".join(sorted(req_n[key])), file=sys.stderr)
            print("  y: " + ", ".join(sorted(req_y[key])), file=sys.stderr)
        raise RuntimeError("conflicting upstream requirements for %s" % version)

    wrong_y = sorted(
        key for key, value in frag_cfg.items() if key in req_y and value != "y"
    )
    if wrong_y:
        for key in wrong_y:
            print(
                "ERROR: %s sets %s=%s but upstream requires y:"
                % (version, key, frag_cfg[key]),
                file=sys.stderr,
            )
            print("  " + ", ".join(sorted(req_y[key])), file=sys.stderr)
        raise RuntimeError("fragment disagrees with upstream y for %s" % version)

    mask = sorted(
        key for key, value in frag_cfg.items() if value != "n" and key in req_n
    )
    return series, refs, mask


def write_mask(path, mask):
    with open(path, "w", encoding="utf-8") as fh:
        fh.write("# Generated by scripts/vintf-mask.py from upstream kernel/configs.\n")
        fh.write("# Do not edit; bootstrap-gki.sh regenerates this for each build.\n")
        for key in mask:
            fh.write(key + "\n")


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument(
        "--version",
        action="append",
        dest="versions",
        help="version descriptor name (repeatable)",
    )
    ap.add_argument("--all", action="store_true", help="process every versions/*.conf")
    ap.add_argument("-o", "--output", help="write mask list for a single version")
    ap.add_argument(
        "--ref",
        action="append",
        dest="refs",
        help="override upstream kernel/configs ref(s)",
    )
    args = ap.parse_args()

    versions = args.versions or []
    if args.all:
        versions = sorted(
            os.path.basename(p)[:-5]
            for p in (
                os.path.join(ROOT, "versions", n)
                for n in os.listdir(os.path.join(ROOT, "versions"))
                if n.endswith(".conf")
            )
        )
    if not versions:
        ap.error("use --version VERSION or --all")
    if args.output and len(versions) != 1:
        ap.error("--output requires exactly one version")

    refs = args.refs
    if refs is None:
        try:
            refs = load_refs()
        except Exception as exc:
            print(
                "ERROR: fetching upstream kernel/configs refs: %s" % exc,
                file=sys.stderr,
            )
            return 1
    failed = False
    for version in versions:
        try:
            series, used_refs, mask = compute(version, refs)
        except Exception as exc:
            print("ERROR: %s: %s" % (version, exc), file=sys.stderr)
            failed = True
            continue
        if args.output:
            write_mask(args.output, mask)
            print(
                "vintf-mask: %s (%s) -> %s; refs=%s"
                % (version, series, ", ".join(mask) or "(none)", ",".join(used_refs)),
                file=sys.stderr,
            )
        else:
            print(
                "%s (%s, refs=%s): %s"
                % (version, series, ",".join(used_refs), ", ".join(mask) or "(none)")
            )
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
