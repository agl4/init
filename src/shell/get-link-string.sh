#!/usr/bin/env bash

set -eu

# Default values
LENGTH=4
PREFIX="L-"
CHARSET="A-Z0-9"
LOWER_CASE=
UPPER_CASE=

# Function to display help message
show_help() {
  cat <<EOF
Usage: $0 [OPTIONS]

Generate a random uppercase alphanumerical string with a configurable prefix.

Options:
  -l LENGTH   Set the length of the random string (default: 4)
  -p PREFIX   Set the prefix for the output string (default: 'L-')
  -n          Exclude numerical characters from the random string
  -h          Show this help message and exit

Example Usage:
  $0 -l 6 -p CUSTOM-    Generates a string like CUSTOM-XFJRT2
  $0 -n                 Generates a string like L-WJKM (letters only)
EOF
}

# Parse command-line options
while getopts l:p:nhLU opt; do
  case "$opt" in
    l)
      if [[ "$OPTARG" =~ ^[0-9]+$ ]]; then
        LENGTH=$OPTARG
      else
        echo "Error: Length must be a numeric value."
        exit 1
      fi
      ;;
    U) UPPER_CASE=1 ;;
    L) LOWER_CASE=1 ;;
    p) PREFIX=$OPTARG ;;
    n) CHARSET="A-Z" ;;
    h) show_help; exit 0 ;;
    *) echo "Error: Invalid option -$OPTARG"; exit 1 ;;
  esac
done

# Generate random string. LC_ALL=C, because macOS tr rejects random bytes in UTF-8.
# tr reads a fixed amount, so it never depends on SIGPIPE: where that signal is
# ignored (GitHub Actions), tr | head hangs on macOS and prints errors on Linux
RANDOM_STRING=
while [ "${#RANDOM_STRING}" -lt "$LENGTH" ]; do
    RANDOM_STRING+=$(head -c 512 /dev/urandom | LC_ALL=C tr -dc "$CHARSET")
done
RANDOM_STRING=${RANDOM_STRING:0:$LENGTH}

# Output final result
if [ -n "$UPPER_CASE" ] ; then
    echo "$PREFIX$RANDOM_STRING" | tr '[:lower:]' '[:upper:]'
elif [ -n "$LOWER_CASE" ] ; then
    echo "$PREFIX$RANDOM_STRING" | tr '[:upper:]' '[:lower:]'
else
    echo "$PREFIX$RANDOM_STRING"
fi
