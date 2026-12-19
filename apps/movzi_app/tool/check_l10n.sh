#!/usr/bin/env sh
# Fails when the checked-in app_localizations.dart does not match the catalogues.
# Run it in the build: a regeneration that changes a file has to fail loudly, not
# land as a quiet diff nobody reads (audit page 12).
set -eu
cd "$(dirname "$0")/../lib/l10n"
python3 ../../tool/gen_l10n.py --check
