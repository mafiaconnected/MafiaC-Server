# =============================================================================
#  MafiaC-Server - the Unix build (Linux; macOS and FreeBSD by the same path).
#
#  What is built - the Server program, its sources and include dirs - is premake5.lua's, the list Windows
#  builds from too, written for make by jbuild/make/premake.mk. This file says how it links (an INSTALLED
#  Galactic, %galactic_home%, and Dependencies, %jdependencies_home%) and embeds MafiaCServer.tar.
#
#      make / make debug / make release     Lib/<platform>/<Debug|Release>/Server[_d]
#      make JS=0                            without the JavaScript backend (FreeBSD's default: no SpiderMonkey there)
#      make archive                         MafiaCServer.tar again, from Data/
#      make clean / make help
# =============================================================================

JBUILD ?= jbuild

# The server's own code keeps common.mk's flags, not premake.mk's third-party ones.
PREMAKE_CODE := own

include $(JBUILD)/make/common.mk
include $(JBUILD)/make/dependencies.mk
include $(JBUILD)/make/spidermonkey.mk
include $(JBUILD)/make/galactic.mk

# Where the CMake build installed the program, per configuration as on Windows.
BINDIR := $(LIBDIR)

# The root CMakeLists' defines that galactic.mk does not already set (GALACTIC_OPENSSL, CURL_STATICLIB,
# SDL2_STATIC). On Windows they are premake5.lua's, at workspace scope, which the fragment leaves out.
DEFINES_EXTRA += -DENGINE_STATIC=1 -DASMJIT_STATIC

ifeq ($(JS),1)
  MAFIAC_JS_LDLIBS := -lJSScripting_static
else
  DEFINES_EXTRA  += -DMAFIAC_SERVER_NO_JS=1
  MAFIAC_JS_LDLIBS :=
endif

# Server/CMakeLists.txt's UNIX link list, on Galactic's current dependencies (lua 5.4, jpeg, zstd, bzip2)
# with curl and TLS as jbuild's CURL_LDLIBS/TLS_LDLIBS say: the Dependencies' curl_static and LibreSSL, static, so the
# server runs without the libcurl/libssl packages (Linux, FreeBSD and macOS).
MAFIAC_MODULES := -lMultiplayer_static -lNetwork_static -lScripting_static $(MAFIAC_JS_LDLIBS) \
                -lSquirrelScripting_static -lLuaScripting_static -lFileIntegrity_static
ifeq ($(HOST_OS),Darwin)
  TOOL_LDLIBS := $(MAFIAC_MODULES) -lsqstdlib_static -lsquirrel_static -llua54_static \
                 -lRakNet_static -lenet_static -lmongoose7_static $(CURL_LDLIBS) $(GALACTIC_LDLIBS)
  TOOL_LDFLAGS := $(GALACTIC_LDFLAGS) -Wl,-rpath,@loader_path
else
  TOOL_LDLIBS := -Wl,--start-group $(MAFIAC_MODULES) -lsqstdlib_static -lsquirrel_static -llua54_static \
                 -lRakNet_static -lenet_static -lmongoose7_static -Wl,--end-group \
                 $(CURL_LDLIBS) $(GALACTIC_LDLIBS)
  TOOL_LDFLAGS := $(GALACTIC_LDFLAGS) -Wl,-rpath,'$$ORIGIN'
endif
TOOL_LDLIBS += $(SPIDERMONKEY_LDLIBS)
TOOL_LDFLAGS += $(SPIDERMONKEY_LDFLAGS)

include $(JBUILD)/make/premake.mk

# ---- MafiaCServer.tar, embedded --------------------------------------------
# Windows has it as a resource (Server/Resource.rc). Here it is a C array in MafiaCServerArchive.h, as the CMake
# build's bin2h made one: MAFIAC_SERVER, guarded by MAFIAC_SERVER_ARCHIVE_H, which Main.cpp looks for.
# od and awk are POSIX, so this needs nothing installed.
ARCHIVE_HEADER := .jbuild/generated/MafiaCServerArchive.h

$(ARCHIVE_HEADER): MafiaCServer.tar
	@mkdir -p $(dir $@)
	$(ECHO) '$(_C_LINK)[BIN2H]$(_C_OFF) %s\n' '$@'
	$(Q){ printf '#pragma once\n#ifndef MAFIAC_SERVER_ARCHIVE_H\n#define MAFIAC_SERVER_ARCHIVE_H\n\n'; \
	      printf 'static const unsigned char MAFIAC_SERVER[] = {\n'; \
	      od -An -v -tx1 MafiaCServer.tar | awk '{ line = ""; for (i = 1; i <= NF; i++) line = line "0x" $$i ","; print line }'; \
	      printf '};\n\n#endif\n'; } > $@.tmp && mv $@.tmp $@

$(OBJROOT)/Server/Main.cpp.o: $(ARCHIVE_HEADER)

# ---- make archive: MafiaCServer.tar again (Update Archive.bat's counterpart) -
# The Data folder, at the archive's root as 7-Zip packs it.
ARCHIVE_DATA := $(filter-out %.bak,$(notdir $(wildcard Data/*)))

.PHONY: archive
archive:
	tar -cf MafiaCServer.tar -C Data $(ARCHIVE_DATA)
