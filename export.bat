@echo off
setlocal EnableExtensions EnableDelayedExpansion

REM Headless Windows release export for Nebulon Strike (Godot 4.6.3).
REM Usage:
REM   export.bat
REM   export.bat --debug
REM
REM Optional: set GODOT_PATH to Godot_v4.6.3-stable_win64_console.exe (or GUI twin).

pushd "%~dp0" >nul 2>&1
if errorlevel 1 (
	echo [export] ERROR: could not enter project directory: %~dp0
	exit /b 1
)
set "PROJECT_DIR=%CD%"
set "EXPORT_FLAG=--export-release"
set "MODE_LABEL=release"
set "OUT_REL=build\windows\NebulonStrike.exe"

:parse_args
if "%~1"=="" goto args_done
if /I "%~1"=="--debug" (
	set "EXPORT_FLAG=--export-debug"
	set "MODE_LABEL=debug"
	shift
	goto parse_args
)
if /I "%~1"=="--help" goto show_help
if /I "%~1"=="-h" goto show_help
if /I "%~1"=="web" (
	echo [export] Web export was removed. Ship Windows .exe only.
	popd >nul 2>&1
	exit /b 1
)
if /I "%~1"=="windows" shift & goto parse_args
if /I "%~1"=="all" shift & goto parse_args
echo [export] Unknown argument: %~1
goto show_help

:args_done

REM Source gitignored local.env machine settings (KEY=VALUE, # comments).
if exist "%PROJECT_DIR%\local.env" (
    for /f "usebackq eol=# tokens=1,* delims==" %%A in ("%PROJECT_DIR%\local.env") do (
        if not "%%B"=="" set "%%A=%%B"
    )
)
REM local.env GODOT_PATH is the Linux binary — not runnable from cmd.exe.
if defined GODOT_PATH (
    if not "!GODOT_PATH:linux=!"=="!GODOT_PATH!" set "GODOT_PATH="
)

if not defined GODOT_PATH (
    REM local.env GODOT_WIN_PATH (native Windows .exe)
    if defined GODOT_WIN_PATH if exist "%GODOT_WIN_PATH%" set "GODOT_PATH=%GODOT_WIN_PATH%"
)
if not defined GODOT_PATH (
    REM local.env GODOT_DIR — WSL path (/home/…) → UNC via wslpath
    if defined GODOT_DIR (
        set "GDIR=%GODOT_DIR%"
        if "!GDIR:~0,1!"=="/" (
            where wsl >nul 2>&1
            if not errorlevel 1 (
                for /f "usebackq delims=" %%W in (`wsl --cd / wslpath -w "!GDIR!"`) do set "GDIR=%%W"
            )
        )
        if exist "!GDIR!\Godot_v4.6.3-stable_win64_console.exe" set "GODOT_PATH=!GDIR!\Godot_v4.6.3-stable_win64_console.exe"
        if exist "!GDIR!\Godot_v4.6.3-stable_win64.exe" set "GODOT_PATH=!GDIR!\Godot_v4.6.3-stable_win64.exe"
    )
)

if not defined GODOT_PATH (
	if exist "C:\Users\%USERNAME%\workspace\godot\Godot_v4.6.3-stable_win64_console.exe" (
		set "GODOT_PATH=C:\Users\%USERNAME%\workspace\godot\Godot_v4.6.3-stable_win64_console.exe"
	) else if exist "%~dp0..\godot\Godot_v4.6.3-stable_win64_console.exe" (
		set "GODOT_PATH=%~dp0..\godot\Godot_v4.6.3-stable_win64_console.exe"
	) else if exist "C:\Godot\Godot_v4.6.3-stable_win64_console.exe" (
		set "GODOT_PATH=C:\Godot\Godot_v4.6.3-stable_win64_console.exe"
	) else if exist "%USERPROFILE%\workspace\godot\Godot_v4.6.3-stable_win64_console.exe" (
		set "GODOT_PATH=%USERPROFILE%\workspace\godot\Godot_v4.6.3-stable_win64_console.exe"
	)
)

if not defined GODOT_PATH (
	echo [export] ERROR: set GODOT_PATH to Godot 4.6.3 win64 console or GUI .exe
	exit /b 1
)
if not exist "%GODOT_PATH%" (
	echo [export] ERROR: Godot not found: %GODOT_PATH%
	exit /b 1
)

if not exist "%PROJECT_DIR%\export_presets.cfg" (
	echo [export] ERROR: export_presets.cfg missing.
	exit /b 1
)

set "TEMPLATE_DIR=%APPDATA%\Godot\export_templates\4.6.3.stable"
if not exist "%TEMPLATE_DIR%" (
	echo [export] ERROR: templates not at %TEMPLATE_DIR%
	echo Install via Editor -^> Manage Export Templates, then re-run. See docs\EXPORT.md
	exit /b 1
)

echo [export] Godot: %GODOT_PATH%
echo [export] Project: %PROJECT_DIR%
echo [export] Templates: %TEMPLATE_DIR%
echo [export] Target: windows (%MODE_LABEL%)
echo.

set "OUT_FULL=%PROJECT_DIR%\%OUT_REL%"
for %%I in ("%OUT_FULL%") do set "OUT_DIR=%%~dpI"
if not exist "%OUT_DIR%" mkdir "%OUT_DIR%"

echo [export] Exporting [%MODE_LABEL%] "Windows Desktop" -^> %OUT_REL%
"%GODOT_PATH%" --headless --path "%PROJECT_DIR%" %EXPORT_FLAG% "Windows Desktop" "%OUT_FULL%"
if errorlevel 1 (
	echo [export] FAILED
	popd >nul 2>&1
	exit /b 1
)
if not exist "%OUT_FULL%" (
	echo [export] FAILED: output missing %OUT_FULL%
	popd >nul 2>&1
	exit /b 1
)
echo [export] OK -^> %OUT_FULL%
echo.
echo [export] Done.
echo   Windows: %OUT_FULL%
popd >nul 2>&1
exit /b 0

:show_help
echo Usage: export.bat [--debug]
echo   Windows Desktop -^> build\windows\NebulonStrike.exe
echo   --debug   Debug export (keeps debug menu^)
echo.
echo Set GODOT_PATH if the binary is not auto-detected.
echo Templates: %%APPDATA%%\Godot\export_templates\4.6.3.stable\
popd >nul 2>&1
exit /b 0
