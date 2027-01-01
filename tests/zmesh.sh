#!/usr/bin/env bash
set -euo pipefail

tests=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
src=$(cd "${1:?provide the patched zmesh-agent package directory}" && pwd)
cd "$tmp"
cc=${CC:-clang}
flags=(-std=gnu11 -Os -DZMESH_STATIC_ONLY -DZMESH_WIRED_ONLY
  '-DWIRED_CONTROLLER_FILE="controller"' -I"$src/include" -I"$src")
"$cc" "${flags[@]}" -c "$src"/src/common/zmesh_{common,crypto,1905}.c \
  "$src"/src/agent/zmesh_{agent_core,agent_net,fttr_adopt,onboard_fsm}.c
export ZMESH_DRY_RUN=1
# The framework suite registers its own backends and requires an empty registry.
"$cc" "${flags[@]}" ./*.o "$src/src/agent/zmesh_agent_modules.c" "$src/tests/test_zmesh_agent.c" -o test_zmesh_agent
./test_zmesh_agent
flags+=(-DZMESH_AGENT_MOD_ZWRT)
"$cc" "${flags[@]}" -c "$src/src/agent/zmesh_agent_modules.c"
"$cc" "${flags[@]}" ./*.o "$tests/zmesh.c" -o ax6600
"$cc" "${flags[@]}" -c "$src/src/backends/backend_zwrt.c"
for suite in test_zwrt_fttr test_zwrt_ft_sae; do
  "$cc" "${flags[@]}" ./*.o "$src/tests/$suite.c" -o "$suite"
  "./$suite"
done
cat > uci <<'MOCK'
#!/bin/sh
echo "$*" >> uci.log
[ "$1" != commit ] || [ -z "${FAIL_COMMIT:-}" ]
MOCK
chmod +x uci
PATH="$tmp:$PATH" ./ax6600
printf '%s\n' default_radio0.ssid=failed default_radio0.ssid=before default_radio0.ssid=after \
  iot.ssid=custom iot.ssid=custom iot.ssid=custom managed.ssid=resume > expected
sed -n 's/^set wireless\.\(.*\.ssid=.*\)/\1/p' uci.log > actual
diff -u expected actual
if grep -E '^set wireless\..*\.disabled=' uci.log; then exit 1; fi
echo '[PASS] AX6600 managed AP selection and failed wireless commits'
