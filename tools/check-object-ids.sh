#!/bin/sh
# Fails when an AL object under app/ declares an ID outside the app.json idRanges (73741150-73741189).
cd "$(dirname "$0")/.." || exit 2
bad=$(grep -rhoE '^[[:space:]]*(table|tableextension|page|pageextension|codeunit|enum|enumextension|permissionset|permissionsetextension|query|report|xmlport)[[:space:]]+[0-9]+' app --include=*.al | awk '{id=$2; if (id<73741150 || id>73741189) print $0}')
if [ -n "$bad" ]; then echo "Object IDs outside 73741150-73741189:"; echo "$bad"; exit 1; fi
grep -q '"from": 73741150' app/app.json && grep -q '"to": 73741189' app/app.json || { echo "app.json idRanges not 73741150-73741189"; exit 1; }
echo "OK: all app object IDs within 73741150-73741189"
