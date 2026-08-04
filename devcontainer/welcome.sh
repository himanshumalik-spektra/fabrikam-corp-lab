#!/usr/bin/env bash
# Printed each time a terminal attaches to the Codespace.

cat <<'BANNER'

  Fabrikam Corp - E-Commerce Platform Backend
  ===========================================

  This fork has no issues or pull requests yet - forking never copies them.
  Create them in your own fork with one command:

      bash lab/setup-lab.sh --dry-run     # preview, changes nothing
      bash lab/setup-lab.sh               # 32 issues + 5 pull requests

  Then explore the code:

      python3 demo.py     # run every flow and see the output
      pytest -q           # run the test suite

BANNER
