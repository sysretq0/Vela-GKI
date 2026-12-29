#!/usr/bin/env python3
"""Check a built kernel's Module.symvers against the GKI KMI ABI XML.

Every symbol listed in android/abi_gki_aarch64.xml must exist in
Module.symvers and its genksyms CRC must match the ABI XML.  Catches both
removed/renamed exports and struct-layout changes that shift a CRC (the
latter is what makes stock vendor modules refuse to load).
"""
import argparse
import sys
import xml.etree.ElementTree as ET


def load_abi(xml_path):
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
    ap.add_argument("abi_xml", help="path to android/abi_gki_aarch64.xml")
    ap.add_argument("symvers", help="path to built Module.symvers")
    ap.add_argument("--show", type=int, default=25, help="max symbols to print per error list")
    args = ap.parse_args()

    abi = load_abi(args.abi_xml)
    built = load_symvers(args.symvers)
    if not abi:
        raise SystemExit("no symbols parsed from %s" % args.abi_xml)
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
