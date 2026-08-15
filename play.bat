@echo off
setlocal EnableExtensions EnableDelayedExpansion

REM Quick Windows launcher for Nebulon Strike (Godot 4.6).
REM Usage:
REM   play.bat           Start the game
REM   play.bat --clean   Clean Godot cache first, then start
REM   play.bat --help
REM
REM Optional: set GODOT_PATH to a Godot 4.6.3 win64 .exe before running.
REM Works from Explorer / cmd, including \\wsl$\... project paths (via pushd).
REM Reads gitignored local.env (GODOT_WIN_PATH / GODOT_DIR) like ./play does.

REM pushd maps UNC (\\wsl$\... / \\wsl.localhost\...) to a drive letter;
REM plain "cd" fails on UNC under cmd.exe.
pushd "%~dp0" >nul 2>&1
if errorlevel 1 (
    echo [play] ERROR: could not enter project directory:
    echo   %~dp0
    exit /b 1
)
set "PROJECT_DIR=%CD%"
set "CLEAN_CACHE=0"
set "GODOT_ARGS="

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

:parse_args
if "%~1"=="" goto args_done
if /I "%~1"=="--clean" (
    set "CLEAN_CACHE=1"
    shift
    goto parse_args
)
if /I "%~1"=="--help" goto show_help
if /I "%~1"=="-h" goto show_help
set "GODOT_ARGS=!GODOT_ARGS! %~1"
shift
goto parse_args

:args_done

call :resolve_godot
if errorlevel 1 (
    echo [play] No Windows Godot 4.6.3 found.
    echo [play] Fix one of:
    echo   - drop Godot_v4.6.3-stable_win64_console.exe ^(or GUI twin^) in ..\godot\
    echo   - set GODOT_WIN_PATH in local.env to the win64 .exe
    echo   - set GODOT_PATH to the win64 .exe
    echo   - run ./play inside WSL instead
    popd >nul 2>&1
    exit /b 1
)

if "%CLEAN_CACHE%"=="1" (
    echo [play] Cleaning cache...
    if exist "%PROJECT_DIR%\.godot" rmdir /s /q "%PROJECT_DIR%\.godot"
    echo [play] Cache cleaned
)

set "LOG_FILE=%PROJECT_DIR%\game.log"
type nul > "%LOG_FILE%"

echo [play] Launching game...
echo Godot: %GODOT%
echo Project: %PROJECT_DIR%
echo Log: %LOG_FILE% (rewritten each run)
echo.

REM Live console + game.log (same idea as ./play | tee).
powershell -NoProfile -ExecutionPolicy Bypass -Command ^
  "$ErrorActionPreference='Continue'; & '%GODOT%' --path '%PROJECT_DIR%' %GODOT_ARGS% 2>&1 | Tee-Object -FilePath '%LOG_FILE%'; exit $LASTEXITCODE"
set "EC=%ERRORLEVEL%"
popd >nul 2>&1
exit /b %EC%

:show_help
echo Usage: play.bat [--clean]
echo.
echo   play.bat          Start the game immediately
echo   play.bat --clean  Clean Godot cache first, then start the game
echo   play.bat --help   Show this help
echo.
echo Optional env:
echo   GODOT_PATH   Full path to Godot 4.6.3 win64 .exe
popd >nul 2>&1
exit /b 0

:resolve_godot
REM 1) Explicit override
if defined GODOT_PATH (
    if exist "%GODOT_PATH%" (
        set "GODOT=%GODOT_PATH%"
        exit /b 0
    )
    echo [play] GODOT_PATH set but file missing: %GODOT_PATH%
)

REM 1b) local.env GODOT_WIN_PATH (native Windows .exe)
if defined GODOT_WIN_PATH (
    if exist "%GODOT_WIN_PATH%" (
        set "GODOT=%GODOT_WIN_PATH%"
        exit /b 0
    )
    echo [play] GODOT_WIN_PATH set but file missing: %GODOT_WIN_PATH%
)

REM 1c) local.env GODOT_DIR — WSL path (/home/…) → UNC via wslpath
if defined GODOT_DIR (
    set "GDIR=%GODOT_DIR%"
    if "!GDIR:~0,1!"=="/" (
        where wsl >nul 2>&1
        if not errorlevel 1 (
            for /f "usebackq delims=" %%W in (`wsl --cd / wslpath -w "!GDIR!"`) do set "GDIR=%%W"
        )
    )
    if exist "!GDIR!\Godot_v4.6.3-stable_win64_console.exe" (
        set "GODOT=!GDIR!\Godot_v4.6.3-stable_win64_console.exe"
        exit /b 0
    )
    if exist "!GDIR!\Godot_v4.6.3-stable_win64.exe" (
        set "GODOT=!GDIR!\Godot_v4.6.3-stable_win64.exe"
        exit /b 0
    )
)

REM 2) Sibling folder next to this repo (matches Linux layout)
if exist "%PROJECT_DIR%\..\godot\Godot_v4.6.3-stable_win64_console.exe" (
    for %%I in ("%PROJECT_DIR%\..\godot\Godot_v4.6.3-stable_win64_console.exe") do set "GODOT=%%~fI"
    exit /b 0
)
if exist "%PROJECT_DIR%\..\godot\Godot_v4.6.3-stable_win64.exe" (
    for %%I in ("%PROJECT_DIR%\..\godot\Godot_v4.6.3-stable_win64.exe") do set "GODOT=%%~fI"
    exit /b 0
)

REM 3) Shared multi-user install (%PUBLIC%\NebulonStrike)
if exist "%PUBLIC%\NebulonStrike\bin\Godot_v4.6.3-stable_win64.exe" (
    set "GODOT=%PUBLIC%\NebulonStrike\bin\Godot_v4.6.3-stable_win64.exe"
    exit /b 0
)
if exist "%LOCALAPPDATA%\NebulonStrike\bin\Godot_v4.6.3-stable_win64.exe" (
    set "GODOT=%LOCALAPPDATA%\NebulonStrike\bin\Godot_v4.6.3-stable_win64.exe"
    exit /b 0
)
if exist "%LOCALAPPDATA%\NebulonStrike\Godot_v4.6.3-stable_win64.exe" (
    set "GODOT=%LOCALAPPDATA%\NebulonStrike\Godot_v4.6.3-stable_win64.exe"
    exit /b 0
)

REM 4) Common desktop / download locations
if exist "%USERPROFILE%\OneDrive\Desktop\Godot_v4.6.3-stable_win64.exe" (
    set "GODOT=%USERPROFILE%\OneDrive\Desktop\Godot_v4.6.3-stable_win64.exe"
    exit /b 0
)
if exist "%USERPROFILE%\Desktop\Godot_v4.6.3-stable_win64.exe" (
    set "GODOT=%USERPROFILE%\Desktop\Godot_v4.6.3-stable_win64.exe"
    exit /b 0
)
if exist "%USERPROFILE%\Downloads\Godot_v4.6.3-stable_win64.exe" (
    set "GODOT=%USERPROFILE%\Downloads\Godot_v4.6.3-stable_win64.exe"
    exit /b 0
)

exit /b 1
