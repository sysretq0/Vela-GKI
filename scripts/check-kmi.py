#!/usr/bin/env python3
"""Check a built kernel's Module.symvers against the GKI KMI ABI definition.

Every symbol listed in the stock ABI definition must exist in Module.symvers
and its genksyms CRC must match.  Catches both removed/renamed exports and
struct-layout changes that shift a CRC (the latter is what makes stock vendor
modules refuse to load).

5.10/5.15 use the libabigail XML definition (android/abi_gki_aarch64.xml);
6.1+ use the STG text definition (android/abi_gki_aarch64.stg).  The format
is picked from the file suffix.
"""
import argparse
import re
import sys
import xml.etree.ElementTree as ET


def load_abi_xml(xml_path):
    """Return {symbol_name: crc_int} from the GKI ABI XML."""
    root = ET.parse(xml_path).getroot()
    symbols = {}
    dupes = []
    for sym in root.iter("elf-symbol"):
        name = sym.get("name")
        crc_hex = sym.get("crc")
        if not name or not crc_hex:
            continue
        crc = int(crc_hex, 16)
        if name in symbols and symbols[name] != crc:
            dupes.append(name)
        symbols[name] = crc
    if dupes:
        raise SystemExit("ABI XML has conflicting CRCs for: %s" % ", ".join(sorted(set(dupes))[:10]))
    return symbols


def load_abi_stg(stg_path):
    """Return {symbol_name: crc_int} from the GKI ABI STG definition.

    STG records look like:

        elf_symbol {
          id: 0xd5cb4002
          name: "module_layout"
          ...
          crc: 0xea759d7f
          ...
        }
    """
    symbols = {}
    dupes = []
    in_symbol = False
    name = None
    crc = None
    name_re = re.compile(r'^\s*name:\s*"([^"]+)"\s*$')
    crc_re = re.compile(r"^\s*crc:\s*(0x[0-9a-fA-F]+)\s*$")
    with open(stg_path, "r", encoding="utf-8", errors="replace") as f:
        for line in f:
            stripped = line.strip()
            if stripped == "elf_symbol {":
                in_symbol = True
                name = None
                crc = None
                continue
            if not in_symbol:
                continue
            if stripped == "}":
                if name is not None and crc is not None:
                    if name in symbols and symbols[name] != crc:
                        dupes.append(name)
                    symbols[name] = crc
                in_symbol = False
                continue
            m = name_re.match(line)
            if m:
                name = m.group(1)
                continue
            m = crc_re.match(line)
            if m:
                crc = int(m.group(1), 16)
    if dupes:
        raise SystemExit("ABI STG has conflicting CRCs for: %s" % ", ".join(sorted(set(dupes))[:10]))
    return symbols


def load_abi(abi_path):
    if abi_path.endswith(".stg"):
        return load_abi_stg(abi_path)
    return load_abi_xml(abi_path)


def load_symvers(symvers_path):
    """Return {symbol_name: crc_int} from a kernel Module.symvers."""
    symbols = {}
    conflicts = set()
    with open(symvers_path, "r", encoding="utf-8", errors="replace") as f:
        for line in f:
            line = line.strip()
            if not line or line.startswith("#"):
                continue
            parts = line.split()
            if len(parts) < 2:
                continue
            try:
                crc = int(parts[0], 16)
            except ValueError:
                continue
            name = parts[1]
            if name in symbols and symbols[name] != crc:
                conflicts.add(name)
            symbols[name] = crc
    if conflicts:
        raise SystemExit("Module.symvers has conflicting CRCs for: %s" % ", ".join(sorted(conflicts)[:10]))
    return symbols


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("abi_file", help="path to android/abi_gki_aarch64.xml or .stg")
    ap.add_argument("symvers", help="path to built Module.symvers")
    ap.add_argument("--show", type=int, default=25, help="max symbols to print per error list")
    args = ap.parse_args()

    abi = load_abi(args.abi_file)
    built = load_symvers(args.symvers)
    if not abi:
        raise SystemExit("no symbols parsed from %s" % args.abi_file)
    if not built:
        raise SystemExit("no symbols parsed from %s" % args.symvers)

    missing = sorted(name for name in abi if name not in built)
    mismatched = sorted(
        (name, abi[name], built[name])
        for name in abi
        if name in built and built[name] != abi[name]
    )

    if missing or mismatched:
        print("KMI CHECK FAILED: %d missing, %d CRC mismatches (of %d ABI symbols)"
              % (len(missing), len(mismatched), len(abi)))
        for name in missing[:args.show]:
            print("  MISSING  %s" % name)
        if len(missing) > args.show:
            print("  ... and %d more missing" % (len(missing) - args.show))
        for name, want, got in mismatched[:args.show]:
            print("  CRC      %s: ABI 0x%08x, built 0x%08x" % (name, want, got))
        if len(mismatched) > args.show:
            print("  ... and %d more CRC mismatches" % (len(mismatched) - args.show))
        return 1

    print("KMI OK: %d/%d ABI symbols present with matching CRCs (built has %d exports)"
          % (len(abi), len(abi), len(built)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
