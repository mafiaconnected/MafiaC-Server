-- MafiaC-Server: the dedicated server, built against INSTALLED Galactic and Dependencies trees. Run from the
-- repository root:
--
--     JBuild.cmd   (Windows: double-click to generate .jbuild\MafiaCServer.sln; BuildAll.bat builds everything)
--     make         (elsewhere: the Makefile, which has premake write .jbuild/make/<target>.mk from this file)
--
-- Mirrors the CMake build (CMakeLists.txt, Server/CMakeLists.txt): one program, Server, from Server/**. On
-- Windows it lands where `cmake --install` put it, Lib\<arch>\<toolset>_static\<Debug|Release>\ - Server.exe
-- and Server_d.exe on both architectures (the CMake build's DISABLE_ARCH_POSTFIX) - with the SpiderMonkey DLL
-- beside it. Elsewhere it is Lib/<platform>/<Debug|Release>/Server[_d]. The shared premake files come from the
-- jbuild submodule.

include "jbuild/premake/Common.lua"
include "jbuild/premake/Dependencies.lua"
include "jbuild/premake/Galactic.lua"
include "jbuild/premake/Warnings.lua"
include "jbuild/premake/SpiderMonkey.lua"

-- AFTER Common.lua (overrides its support_winxp()).
include "jbuild/premake/XP.lua"

local rootPath = ""
local WINDOWS_TARGET = os.target() == "windows"

common_options("v143")
warnings_options()

-- As Galactic is built: the libraries the server links are built that way, and what links them has to match
-- (YY-Thunks for the Win32 APIs XP lacks; jbuild's CRT - msvcrt.dll in Release, the static UCRT in Debug).
xp_options { supportWinXP = "on" }

-- The solution's paths name these; the Makefile finds its own (jbuild/make/dependencies.mk, galactic.mk).
if WINDOWS_TARGET then
	for _, name in ipairs({ "galactic_home", "jdependencies_home", "jspidermonkey_home" }) do
		if not os.getenv(name) then
			error("%" .. name .. "% is not set")
		end
	end
end

workspace "MafiaCServer"
	location ".jbuild"
	startproject "Server"
	configurations { "Debug", "Release" }
	platforms (common_platforms())   -- --architecture (x86,x64,arm,arm64 / all); default x86,x64
	warnings "Default"               -- /W3, the CMake build's CUSTOM_MSVC_WARNING_LEVEL

	-- ORDER IS LOAD-BEARING - see Common.lua. Search paths are tried in append order.
	common_workspace()
	xp_workspace()
	dependencies_workspace()
	galactic_workspace()
	warnings_workspace()
	spidermonkey_workspace()

	-- The root CMakeLists' defines, for every project: UNICODE/_UNICODE come from characterset "Unicode",
	-- ENGINE_STATIC=1 / GALACTIC_OPENSSL=1 from galactic_workspace(), CURL_STATICLIB / SDL2_STATIC /
	-- ASMJIT_STATIC from dependencies_workspace(), and its mongoose7 include from there too. Off Windows the
	-- Makefile sets them (the fragment carries only what a project adds).

	filter {}

-- --------------------------------------------------------------------------------------------
-- Server (Server/CMakeLists.txt): every .cpp/.h/.rc under Server, its own folder on the include path.
project "Server"
	location ".jbuild/Projects"
	kind "ConsoleApp"
	common_project()

	-- Where the CMake build installed it, and named as it was: no architecture in the name.
	targetdir (LINK_LIBRARIES)
	filter { "configurations:Debug", "not kind:StaticLib" }
		targetsuffix "_d"
	filter { "not configurations:Debug", "not kind:StaticLib" }
		targetsuffix ""
	filter {}

	files {
		rootPath .. "Server/**.cpp",
		rootPath .. "Server/**.h",
		rootPath .. "Server/**.rc",
	}
	vpaths {
		["Header Files/*"] = { rootPath .. "Server/**.h" },
		["Source Files/*"] = { rootPath .. "Server/**.cpp" },
		["Resource Files/*"] = { rootPath .. "Server/**.rc" },
	}
	includedirs { rootPath .. "Server" }

	-- Windows embeds MafiaCServer.tar as a resource (Resource.rc); elsewhere the Makefile turns it into
	-- MafiaCServerArchive.h here, as the CMake build's bin2h step did.
	if not WINDOWS_TARGET then
		includedirs { rootPath .. ".jbuild/generated" }
	end

	pchheader "pch.h"
	pchsource (rootPath .. "Server/pch.cpp")

	-- The manifest is Resource.rc's (CMake: /MANIFEST:NO); a second from the linker is CVT1100.
	manifest "Off"

	-- Server/CMakeLists.txt's link list. Off Windows the Makefile links (TOOL_LDLIBS).
	galactic_links { "Multiplayer", "Network", "Scripting", "JSScripting", "SquirrelScripting", "LuaScripting",
		"FileIntegrity" }
	links {
		"sqstdlib_static", "squirrel_static", "lua54_static",
		"RakNet_static", "enet_static", "mongoose7_static",
		"curl_static", "ssl_static", "crypto_static",
		"advapi32", "shell32",
	}

	-- JSScripting_static's SpiderMonkey, and its DLL beside the program (install_spidermonkey_to("")).
	spidermonkey_links()
	if WINDOWS_TARGET then
		spidermonkey_copy()
	end
	filter {}
