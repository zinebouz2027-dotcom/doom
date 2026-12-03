#!/bin/sh
# Lance tous les tests de la config Doom. Utilisable depuis n'importe où.
cd "$(dirname "$0")/.." || exit 1
root=$(pwd -P)
status=0

echo "== Test statique (syntaxe, cibles load!)"
emacs --batch -Q -l test/check-config.el || status=1

echo
echo "== Tests unitaires (ERT) des modules lisp/"
args=""
for f in test/test-*.el; do
  [ "$f" = "test/test-helper.el" ] || args="$args -l $root/$f"
done
# shellcheck disable=SC2086
emacs --batch -Q -L "$root/test" -l "$root/test/test-helper.el" $args \
      -f ert-run-tests-batch-and-exit || status=1

exit $status
