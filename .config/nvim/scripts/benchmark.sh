#!/usr/bin/env bash
# Startup benchmarks for the adjacent Makefile. Keep partial results private.
set -euo pipefail
reports=${2:-.benchmarks}
tmp=$(mktemp -d "${TMPDIR:-/tmp}/nvim-bench.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
export LC_NUMERIC=C

measure() {
  local i TIMEFORMAT=%3R
  for i in {1..10}; do
    if ! { time nvim "$@" --headless '+if !empty(v:errmsg) | cquit 1 | endif' +qa \
      >/dev/null 2>"$tmp/err"; } 2>"$tmp/time"; then
      echo "Startup failed on run $i" >&2
      cat "$tmp/err" >&2
      return 1
    fi
    cat "$tmp/time"
  done | sort -n | awk '
    !/^[0-9]+[.][0-9]+$/ { exit 1 }
    { sample[NR]=$1; sum+=$1 }
    END {
      if (NR != 10) exit 1
      printf "Average: %.3fs\n", sum/NR
      printf "Min:     %.3fs\n", sample[1]
      printf "Max:     %.3fs\n", sample[10]
      printf "Median:  %.3fs\n", (sample[5]+sample[6])/2
    }'
}

save_report() {
  local output
  output="$reports/bench_$(date +%Y%m%d_%H%M%S)_$$_$1.txt"
  mkdir -p "$reports"
  {
    echo "# Neovim Startup Benchmark - $(date)"
    echo "# Neovim version:"
    nvim --version | sed -n '1p'
    echo
    echo "## Timing Summary (10 runs):"
    measure
    echo
    echo "## Detailed Startup Analysis:"
    nvim --startuptime "$tmp/$1.log" --headless '+if !empty(v:errmsg) | cquit 1 | endif' +qa
    head -20 "$tmp/$1.log"
    echo "..."
    tail -10 "$tmp/$1.log"
  } > "$tmp/report"
  mv "$tmp/report" "$output"
  echo "Benchmark saved to $output"
  saved="$output"
}

compare() {
  printf '%s\n' "$1"
  grep -A 4 'Timing Summary' "$2"
  printf '%s\n' "$3"
  grep -A 4 'Timing Summary' "$4"
  awk '/^Average:/ { avg[++n]=$2+0 }
    END {
      if (n != 2) exit 1
      diff=avg[2]-avg[1]
      printf "Change: %+.3fs", diff
      if (avg[1] > 0) printf " (%+.1f%%)", diff*100/avg[1]
      print ""
    }' "$2" "$4"
}

case "$1" in
  bench) measure ;;
  bench-noplugins) measure --clean ;;
  bench-save) save_report run ;;
  bench-reset)
    save_report before
    before=$saved
    make reset
    make plugins
    save_report after
    compare "Before reset" "$before" "After reset" "$saved"
    ;;
  bench-vs)
    echo "Measuring with and without plugins..."
    { echo "Timing Summary"; measure; } > "$tmp/with"
    { echo "Timing Summary"; measure --clean; } > "$tmp/without"
    compare "Without plugins" "$tmp/without" "With plugins" "$tmp/with"
    ;;
  bench-compare)
    shopt -s nullglob
    files=("$reports"/bench_*.txt)
    if [ "${#files[@]}" -eq 0 ]; then
      echo "No reports. Run make bench-save first." >&2
      exit 1
    fi
    printf '%s\n' "${files[@]}" | nl
    read -rp "First benchmark number: " first
    read -rp "Second benchmark number: " second
    for index in "$first" "$second"; do
      if [[ ! $index =~ ^[1-9][0-9]*$ ]] || [ "$index" -gt "${#files[@]}" ]; then
        echo "Invalid benchmark number: $index" >&2
        exit 1
      fi
    done
    compare "First benchmark" "${files[first-1]}" "Second benchmark" "${files[second-1]}"
    ;;
  *) echo "Unknown benchmark: $1" >&2; exit 2 ;;
esac
