#!/bin/bash
# Run an LTspice netlist in batch mode (native macOS LTspice 17) and print the .log as UTF-8.
# Usage: ./run.sh file.cir
cd "$(dirname "$1")" || exit 1
f="$(basename "$1")"
perl -e 'alarm 300; exec @ARGV' /Applications/LTspice.app/Contents/MacOS/LTspice -b "$f"
log="${f%.*}.log"
(iconv -f UTF-16LE -t UTF-8 "$log" 2>/dev/null || cat "$log") | tr -d '\r' | grep -v 'Ignoring empty pin current'
