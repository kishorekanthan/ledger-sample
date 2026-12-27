#!/bin/sh
# The README must end with the sentence that says the data is made up.
cd "$(dirname "$0")" || exit 1
if [ "$(tail -n 1 README.md)" = "All data here is made up." ]; then
  echo "PASS: README.md ends with the made-up data sentence"
else
  echo "FAIL: README.md does not end with 'All data here is made up.'"
  exit 1
fi
