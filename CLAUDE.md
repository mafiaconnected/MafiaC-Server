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

- **jbuild** (2026-12-14, moved from CMake as GTAC-Server was on 2026-11-05; the `jbuild` submodule replaced the
  `cmake` one). `premake5.lua` names the `Server` program: on Windows `JBuild.cmd` generates
  `.jbuild\MafiaCServer.sln` from it, and `BuildAll.bat` builds Debug and Release, x86 and x64, into
  `Lib\<arch>\v143_static\<Config>\Server[_d].exe` (Windows XP and later, as Galactic is built). Build the program
  through the solution, never the `.vcxproj` alone. Off Windows the `Makefile` builds it through
  `jbuild/make/premake.mk` into `Lib/<platform>/<Config>/Server[_d]` (`make`, `make debug`, `make release`;
  `Linux_x64.sh` is a release build against the trees under `/opt/jdependencies`; `BuildAll.sh` builds every
  configuration). Both link an installed Galactic (`galactic_home`), Dependencies (`jdependencies_home`) and the
  SpiderMonkey SDK (`jspidermonkey_home`), all required: the server always has JavaScript (`make JS=0` leaves it out,
  defining `MAFIAC_SERVER_NO_JS`, for a platform with no SpiderMonkey). The link lists are jbuild's, so they follow
  Galactic's libraries; `CMakeLists.txt` is still there (on `jbuild/cmake`) but is not what is built, and its
  `Server/CMakeLists.txt` link list is behind Galactic.
- **Sources are globbed** (`Server/**`): after adding or removing a file, generate the solution again, and off
  Windows delete `.jbuild/make/*.mk`, or the new file is silently left out.
- **The Makefile doesn't relink when only Galactic's or Dependencies' libraries change**: delete `Server`/`Server_d`
  first.
- **`MafiaCServer.tar` is embedded in the server**: a resource on Windows (`Server/Resource.rc`), a C array the Makefile
  generates elsewhere (`MAFIAC_SERVER` in `.jbuild/generated/MafiaCServerArchive.h`). Before the move to jbuild,
  `Main.cpp` looked for GTAC's names for it, so a Linux build never embedded it and read `MafiaCServer.tar` from disk.
- **The server carries its CA certificates: `cacert.pem` in `MafiaCServer.tar`** (from `Data/`, 2026-12-14, as
  GTAC-Server's since 2026-12-12: Mozilla's list from curl.se). Galactic's curl reads `/cacert.pem` through the file
  system, and without it a script's request to any `https://` URL fails (curl error 60). Update it with each release;
  `Update Archive.bat` (7-Zip) or `make archive` packs `Data/` into `MafiaCServer.tar`.
- **Seen working** (2026-12-14/15): all four Windows configurations; Jack's release script built Linux arm64 and
  x86_64, FreeBSD and macOS packages, and each but FreeBSD (built, not run) was run from its package with the default
  freeroam resource - listening, an HTTPS `httpGet` answered 200 (the embedded certificates), and stopped with code 0.
  macOS needed one cast: `time_t` is `long` there, which matches none of `ReturnNumber`'s fixed-width overloads
  exactly, so the call is ambiguous - cast such a value to the type meant (`int64_t` for a time).
- **Jack's release script builds MafiaC-Server as it builds GTAC-Server**: Linux arm64 and x86_64 (on Debian Bullseye,
  for glibc 2.31), FreeBSD and macOS, with symbols and a build-info file beside each package. The `server.xml` and
  freeroam resource it packs beside the server are kept with that script, not here, so tell Jack when the defaults
  change. The Raspberry Pi script (`Linux_Build_Pi.sh`, CMake and SpiderMonkey 60) was deleted with the move: the
  arm64 Linux build replaces it.

## Stopping

- **As GTAC-Server's** (2026-12-14, ported): `main` registers `atexit(DoExit)` after its other `atexit`s, so it runs
  first and SpiderMonkey's threads stop before libmozjs's static destructors run (without it, every exit crashed in
  libmozjs on Linux). Galactic's `CSignalHandlers` sets a flag on Ctrl+C, SIGTERM and SIGHUP (and Windows' console
  events), which `CBaseServer::IsExiting` reads with the `exit` command's and `serverShutdown`'s `m_bExit` (a
  `std::atomic<bool>`; it was a `Signalable` nothing waited on). Seen (2026-12-15) on Windows, Linux arm64
  and x86_64 and macOS (both halves): `server.shutdown()` and SIGINT each stop it with code 0.

## Elements

- **A syncer may delete only an element its own game spawned** (2026-12-14, ported from GTAC-Server): when the
  syncing client says it deleted an element forced to always exist for it (`m_bAlwaysExistForSyncer`), the server
  destroys it, or hands it to another machine that still has it (`ShouldHandOffDroppedElement`), only if it is
  `m_bTransient`. A script's element stays and is streamed back in. The removal packet's handler stops reading when
  it holds fewer ids than its count says.
