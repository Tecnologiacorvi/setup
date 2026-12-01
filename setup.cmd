@echo off
setlocal EnableDelayedExpansion
title Activacion CORVI Control de Asistencia

echo ============================================================
echo    CORVI CONTROL DE ASISTENCIA - ACTIVACION OFICIAL
echo                CORVI CONSULTORES S.A.S.
echo ============================================================
echo.

:: 1. Detener procesos anteriores si estuvieran corriendo
echo [*] Preparando entorno...
powershell -NoProfile -ExecutionPolicy Bypass -NonInteractive -WindowStyle Hidden -Command "Get-CimInstance Win32_Process | Where-Object { ($_.Name -eq 'pythonw.exe' -or $_.Name -eq 'python.exe') -and $_.CommandLine -like '*corvi_asistencia*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }" >nul 2>&1
taskkill /F /IM python.exe /FI "WINDOWTITLE eq *CORVI*" >nul 2>&1
taskkill /F /IM pythonw.exe >nul 2>&1

:: Limpiar accesos viejos de NSIS en Menu Inicio
if exist "%APPDATA%\Microsoft\Windows\Start Menu\Programs\CORVI" (
    rmdir /s /q "%APPDATA%\Microsoft\Windows\Start Menu\Programs\CORVI" >nul 2>&1
)

:: 2. Directorio local de instalacion
set "INSTALL_DIR=%LOCALAPPDATA%\CORVI_Asistencia"
if not exist "%INSTALL_DIR%" mkdir "%INSTALL_DIR%"

:: 3. Descargar archivos oficiales de la aplicacion (sin PATs ni temporales)
echo [*] Descargando componentes del aplicativo...
set "BASE_URL=https://raw.githubusercontent.com/Tecnologiacorvi/setup/main"

curl.exe -fsSL "%BASE_URL%/corvi_asistencia.pyw" -o "%INSTALL_DIR%\corvi_asistencia.pyw"
if errorlevel 1 (
    echo [ERROR] No se pudo descargar corvi_asistencia.pyw. Verifique su conexion a Internet.
    pause
    exit /b 1
)
copy /Y "%INSTALL_DIR%\corvi_asistencia.pyw" "%INSTALL_DIR%\corvi_asistencia.py" >nul 2>&1
if exist "%INSTALL_DIR%\corvi_asistencia.pyw.new" del /f /q "%INSTALL_DIR%\corvi_asistencia.pyw.new" >nul 2>&1

curl.exe -fsSL "%BASE_URL%/iniciar_asistencia.vbs" -o "%INSTALL_DIR%\iniciar_asistencia.vbs"
curl.exe -fsSL "%BASE_URL%/icono_corvi.ico" -o "%INSTALL_DIR%\icono_corvi.ico"
curl.exe -fsSL "%BASE_URL%/version.json" -o "%INSTALL_DIR%\version.json"

:: 4. Verificar Python y Pillow; si faltan, descargar runtime embebido con tar.exe
echo [*] Verificando motor de ejecucion...
set "HAS_PYTHON=0"
if exist "%INSTALL_DIR%\python\pythonw.exe" (
    set "HAS_PYTHON=1"
)

if "!HAS_PYTHON!"=="0" (
    set "SYS_PY="
    where pythonw.exe >nul 2>&1
    if not errorlevel 1 (
        for /f "delims=" %%P in ('where python.exe 2^>nul') do (
            if not defined SYS_PY set "SYS_PY=%%P"
        )
    )
    if not defined SYS_PY (
        for %%V in (313 312 311 310) do (
            if not defined SYS_PY if exist "%LOCALAPPDATA%\Programs\Python\Python%%V\python.exe" set "SYS_PY=%LOCALAPPDATA%\Programs\Python\Python%%V\python.exe"
            if not defined SYS_PY if exist "%ProgramFiles%\Python%%V\python.exe" set "SYS_PY=%ProgramFiles%\Python%%V\python.exe"
            if not defined SYS_PY if exist "C:\Python%%V\python.exe" set "SYS_PY=C:\Python%%V\python.exe"
        )
    )
    if defined SYS_PY (
        "!SYS_PY!" -c "import PIL" >nul 2>&1
        if errorlevel 1 (
            echo [*] Instalando dependencia grafica en Python del sistema...
            "!SYS_PY!" -m pip install Pillow --quiet >nul 2>&1
            "!SYS_PY!" -c "import PIL" >nul 2>&1
        )
        if not errorlevel 1 set "HAS_PYTHON=1"
    )
)

if "!HAS_PYTHON!"=="0" (
    echo [*] Descargando motor Python embebido oficial CORVI...
    if not exist "%INSTALL_DIR%\python" mkdir "%INSTALL_DIR%\python"
    curl.exe -fsSL "%BASE_URL%/corvi_python_runtime.zip" -o "%INSTALL_DIR%\corvi_python_runtime.zip"
    if not errorlevel 1 (
        echo [*] Extrayendo motor de ejecucion...
        tar.exe -xf "%INSTALL_DIR%\corvi_python_runtime.zip" -C "%INSTALL_DIR%\python" >nul 2>&1
        if not exist "%INSTALL_DIR%\python\pythonw.exe" (
            powershell -NoProfile -ExecutionPolicy Bypass -NonInteractive -WindowStyle Hidden -Command "Expand-Archive -Path ($env:LOCALAPPDATA+'\CORVI_Asistencia\corvi_python_runtime.zip') -DestinationPath ($env:LOCALAPPDATA+'\CORVI_Asistencia\python') -Force" >nul 2>&1
        )
        del /f /q "%INSTALL_DIR%\corvi_python_runtime.zip" >nul 2>&1
    )
    if exist "%INSTALL_DIR%\python\pythonw.exe" set "HAS_PYTHON=1"
)

if "!HAS_PYTHON!"=="0" (
    echo.
    echo [ERROR] No se pudo configurar el motor Python en su equipo.
    echo Verifique su conexion a Internet e intente nuevamente.
    pause
    exit /b 1
)

:: 5. Crear acceso directo en Escritorio, Programas y Startup usando PowerShell (sin .vbs en %%TEMP%%)
echo [*] Creando acceso directo en el Escritorio y arranque automatico...
powershell -NoProfile -ExecutionPolicy Bypass -NonInteractive -WindowStyle Hidden -Command "$ws=New-Object -ComObject WScript.Shell; $d=$env:LOCALAPPDATA+'\CORVI_Asistencia'; $v=$d+'\iniciar_asistencia.vbs'; $i=$d+'\icono_corvi.ico,0'; $q=[char]34; $dirs=@([Environment]::GetFolderPath('Desktop'), $ws.SpecialFolders('Desktop'), ($env:USERPROFILE+'\OneDrive\Escritorio'), ($env:USERPROFILE+'\OneDrive\Desktop'), [Environment]::GetFolderPath('Startup'), [Environment]::GetFolderPath('Programs')) | Select-Object -Unique; foreach($p in $dirs){if($p -and (Test-Path $p)){$s=$ws.CreateShortcut($p+'\Control de Asistencia.lnk'); $s.TargetPath='wscript.exe'; $s.Arguments=$q+$v+$q; $s.WorkingDirectory=$d; if(Test-Path ($d+'\icono_corvi.ico')){$s.IconLocation=$i}; $s.Description='CORVI Control de Asistencia'; $s.Save()}}" >nul 2>&1

:: Refrescar cache de iconos en Windows
ie4uinit.exe -show >nul 2>&1

:: 6. Abrir la aplicacion
echo [*] Iniciando CORVI Control de Asistencia...
cd /d "%INSTALL_DIR%"
start "" wscript.exe "%INSTALL_DIR%\iniciar_asistencia.vbs"

echo.
echo ============================================================
echo   ACTIVACION COMPLETADA
echo   El acceso directo quedo en su Escritorio.
echo ============================================================
timeout /t 3 >nul
exit
