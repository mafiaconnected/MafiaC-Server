#!/bin/sh
# The Linux release build, against the trees under /opt/jdependencies unless the usual variables say
# otherwise. The SpiderMonkey SDK (jspidermonkey_home) is required: the server always has JavaScript.
cd "$(dirname "$0")" || exit 1
export jdependencies_home="${jdependencies_home:-/opt/jdependencies/Dependencies}"
export galactic_home="${galactic_home:-/opt/jdependencies/Galactic}"
export jspidermonkey_home="${jspidermonkey_home:-/opt/jdependencies/SpiderMonkey}"
if command -v gmake >/dev/null 2>&1; then MAKE=gmake; else MAKE=make; fi
exec $MAKE -j"$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4)" CONFIG=release "$@"
