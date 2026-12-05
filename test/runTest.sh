#!/bin/sh
# Lance tous les tests de la config Doom. Utilisable depuis n'importe où.
# Les tests sont rangés par sous-domaine : test/<sous-domaine>/test-*.el.
# Test d'intégration MCP (optionnel) : MCP_SERVER_LIB_DIR=/chemin/vers/mcp-server-lib.el
cd "$(dirname "$0")/.." || exit 1
root=$(pwd -P)
status=0

echo "== Test statique (syntaxe, cibles load!)"
emacs --batch -Q -l test/check-config.el || status=1

echo
echo "== Tests unitaires (ERT), par sous-domaine"
args=""
for f in $(find test -mindepth 2 -name 'test-*.el' -not -path 'test/stubs/*' | sort); do
  args="$args -l $root/$f"
done
# shellcheck disable=SC2086
emacs --batch -Q -L "$root/test" -L "$root/test/stubs" -l "$root/test/test-helper.el" $args \
      -f ert-run-tests-batch-and-exit || status=1

echo
if [ -n "$MCP_SERVER_LIB_DIR" ]; then
  echo "== Test d'intégration MCP (vraie mcp-server-lib : $MCP_SERVER_LIB_DIR)"
  emacs --batch -Q -L "$root/test" -L "$root/test/stubs" -L "$MCP_SERVER_LIB_DIR" \
        -l mcp-server-lib -l "$root/test/test-helper.el" \
        -l "$root/test/integration/integration-mcp.el" \
        -f ert-run-tests-batch-and-exit || status=1
else
  echo "== Test d'intégration MCP ignoré (MCP_SERVER_LIB_DIR non défini)"
fi

exit $status
