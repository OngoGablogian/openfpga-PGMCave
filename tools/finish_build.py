#!/usr/bin/env python3
"""Cross-platform port of the checks at the end of Build.ps1 and of
tools/Assert-PocketTiming.ps1: confirm the fit and assembly succeeded, confirm
all four timing corners were measured after the fit with no negative slack,
then bit-reverse ap_core.rbf into the core folder under the name core.json
gives that source folder's bitstream:
    python3 tools/finish_build.py cave       -> pgmcave.rbf_r
    python3 tools/finish_build.py beestorm   -> beestorm.rbf_r"""

import hashlib
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
# Source folder -> bitstream file name (both listed in core.json).
BITSTREAMS = {"cave": "pgmcave.rbf_r", "beestorm": "beestorm.rbf_r"}
CORE_DIR = os.path.join(ROOT, "dist", "Cores", "Ongo.PGMCave")
SOURCE = sys.argv[1] if len(sys.argv) == 2 else None
if SOURCE not in BITSTREAMS:
    sys.exit("usage: finish_build.py " + "|".join(BITSTREAMS))
REPORTS = os.path.join(ROOT, "src", SOURCE, "src", "fpga", "output_files")
HEADER = "model\ttemperature_c\tvoltage_mv\tcheck\tclock\tslack_ns\tendpoint_tns_ns"
KINDS = {"setup", "hold", "recovery", "removal", "mpw"}


def fail(msg):
    sys.exit("ERROR: " + msg)


def read(name):
    with open(os.path.join(REPORTS, name), encoding="utf-8", errors="replace") as fh:
        return fh.read()


def main():
    fit = os.path.join(REPORTS, "ap_core.fit.summary")
    rbf = os.path.join(REPORTS, "ap_core.rbf")
    for path in (fit, rbf):
        if not os.path.isfile(path):
            fail("missing " + path)
    fit_time = os.path.getmtime(fit)
    if os.path.getmtime(rbf) < fit_time:
        fail("ap_core.rbf is older than the fit")
    if not re.search(r"(?m)^Fitter Status\s*:\s*Successful", read("ap_core.fit.summary")):
        fail("the fitter did not succeed")
    if not re.search(r"Assembler Status\s*;\s*Successful", read("ap_core.asm.rpt")):
        fail("the assembler did not succeed")

    for model in ("slow", "fast"):
        for temp in ("85", "0"):
            name = "ap_core.%s.%sC.tsv" % (model, temp)
            path = os.path.join(REPORTS, name)
            if not os.path.isfile(path) or os.path.getmtime(path) < fit_time:
                fail("missing or stale timing report " + name)
            lines = read(name).splitlines()
            if len(lines) < 6 or lines[0] != HEADER:
                fail("incomplete timing report " + name)
            seen, keys = set(), set()
            for line in lines[1:]:
                row = line.split("\t")
                if (len(row) != 7 or row[0] != model or row[1] != temp or row[2] != "1100"
                        or row[3] not in KINDS or not row[4]):
                    fail("unexpected timing row in %s: %r" % (name, line))
                key = (row[3], row[4])
                if key in keys:
                    fail("duplicate timing row %s in %s" % (key, name))
                keys.add(key)
                for value in row[5:7]:
                    if not re.fullmatch(r"[-+]?\d+(?:\.\d+)?", value):
                        fail("invalid timing value in " + name)
                    if float(value) < 0:
                        fail("timing failed: %s %s C %s %s" % (model, temp, row[3], row[4]))
                seen.add(row[3])
            if seen != KINDS:
                fail("missing timing checks in " + name)
            print("timing ok:", name)

    with open(rbf, "rb") as fh:
        data = fh.read()
    if not data:
        fail("Quartus produced an empty bitstream")
    table = bytes(int("{:08b}".format(i)[::-1], 2) for i in range(256))
    reversed_data = data.translate(table)
    name = BITSTREAMS[SOURCE]
    with open(os.path.join(CORE_DIR, name), "wb") as fh:
        fh.write(reversed_data)
    print(name, "sha256:", hashlib.sha256(reversed_data).hexdigest())


if __name__ == "__main__":
    main()
