# CLAUDE.md

Notes for anyone working on the MafiaC server, Claude Code included. Vortrex leads MafiaC; Jack (jack9267) writes the
Galactic engine it is built on and GTAC-Server, and ports fixes between the two servers.

The server is built on Galactic, whose CLAUDE.md applies to anything engine-facing. Its code shares its lineage with
GTAC-Server (`CBaseServer`, RCon, the server listing, element sync), so if you have GTAC-Server, read its CLAUDE.md
too: a fix in one server is often needed in the other.

## Branches and commits

- `nightly` is where work lands; larger features are developed on `feat/...` branches and merged in, and a release
  is `nightly` merged into `main` and tagged with its version (`1.7.0`).
- The version is `MAFIAC_SERVER_VERSION` in `Server/ServerVersion.h`.
- A change ported from GTAC-Server keeps GTAC-Server's commit message, so the two histories can be matched.

## Building

- **CMake**: `Configure_VS2022.bat` (Win32, v143, static CRT) or `VS2022.bat`/`VS2022_x64.bat` on Windows, building
  into `CMake.tmp/` (ignored); `Linux_x64.sh` (Galactic, Dependencies and SpiderMonkey under `/opt/jdependencies`) and
  `Linux_Build_Pi.sh` (a Raspberry Pi 4 on Debian 13, everything from source) on Linux. The `cmake` submodule finds
  Galactic through `galactic_home` and supplies `target_link_spidermonkey`.
- **The link list in `Server/CMakeLists.txt` is behind Galactic** (found 2026-12-14, Windows Debug against Galactic's
  `main` of that day): every source file compiles, but the link fails with 108 unresolved symbols. Galactic now needs
  `jpeg_static` and `zstd_static` from Dependencies and Windows' `bcrypt`, none of which the list names, and the
  SpiderMonkey `target_link_spidermonkey` found didn't match the one `JSScripting_static` was built against
  (unresolved `JS::` functions).
- **GTAC-Server moved to jbuild** (Galactic's premake/Make build, a `jbuild` submodule), which keeps a program's
  libraries in step with Galactic's. Jack's release script builds GTAC-Server for Linux arm64 and x86_64 (on Debian
  Bullseye, for glibc 2.31), FreeBSD and macOS, with symbols and a build-info file beside each package, and will build
  MafiaC-Server the same way once this repo builds with jbuild; until then it refuses. The `server.xml` and freeroam
  resource it packs beside the server are kept with that script, not here, so tell Jack when the defaults change.

## Stopping

- **As GTAC-Server's** (2026-12-14, ported): `main` registers `atexit(DoExit)` after its other `atexit`s, so it runs
  first and SpiderMonkey's threads stop before libmozjs's static destructors run (without it, every exit crashed in
  libmozjs on Linux). Galactic's `CSignalHandlers` sets a flag on Ctrl+C, SIGTERM and SIGHUP (and Windows' console
  events), which `CBaseServer::IsExiting` reads with the `exit` command's and `serverShutdown`'s `m_bExit` (a
  `std::atomic<bool>`; it was a `Signalable` nothing waited on). Compiled here, not yet run; seen working in
  GTAC-Server on Linux and macOS.

## Elements

- **A syncer may delete only an element its own game spawned** (2026-12-14, ported from GTAC-Server): when the
  syncing client says it deleted an element forced to always exist for it (`m_bAlwaysExistForSyncer`), the server
  destroys it, or hands it to another machine that still has it (`ShouldHandOffDroppedElement`), only if it is
  `m_bTransient`. A script's element stays and is streamed back in. The removal packet's handler stops reading when
  it holds fewer ids than its count says.
