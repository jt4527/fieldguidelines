#!/bin/sh
# Builds FS25_FieldGuideLines.zip. The game needs this exact name, with modDesc.xml at the top level of the zip.
set -e
cd "$(dirname "$0")/FS25_FieldGuideLines"
# -FS syncs an existing zip with the folder, so files that were removed don't linger in it
zip -qr -FS ../FS25_FieldGuideLines.zip .
echo "Built FS25_FieldGuideLines.zip"
