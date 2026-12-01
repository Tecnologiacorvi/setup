' =============================================================================
' CORVI CONTROL DE ASISTENCIA - LANZADOR SILENCIOSO WINDOWS (MODO DISCRETO)
' Ejecuta el motor mediante pythonw.exe sin abrir consola CMD ni ventana negra.
' =============================================================================
Option Explicit

Dim WshShell, fso, currentDir, localAppData, programFiles, programFilesX86
Dim pyExe, scriptPath, versions, ver, candidate, pathEnv, pathDirs, pDir, userProfile, errFile

Set WshShell = CreateObject("WScript.Shell")
Set fso = CreateObject("Scripting.FileSystemObject")
currentDir = fso.GetParentFolderName(WScript.ScriptFullName)
WshShell.CurrentDirectory = currentDir

localAppData = WshShell.ExpandEnvironmentStrings("%LOCALAPPDATA%")
programFiles = WshShell.ExpandEnvironmentStrings("%ProgramFiles%")
programFilesX86 = WshShell.ExpandEnvironmentStrings("%ProgramFiles(x86)%")
userProfile = WshShell.ExpandEnvironmentStrings("%USERPROFILE%")

' 1. Prioridad absoluta: Python embebido en carpeta de instalacion
pyExe = ""
If fso.FileExists(currentDir & "\python\pythonw.exe") Then
    pyExe = currentDir & "\python\pythonw.exe"
ElseIf fso.FileExists(localAppData & "\CORVI_Asistencia\python\pythonw.exe") Then
    pyExe = localAppData & "\CORVI_Asistencia\python\pythonw.exe"
End If

' 2. Fallback: Python 3.13 / 3.12 / 3.11 / 3.10 en rutas estandar
If pyExe = "" Then
    versions = Array("313", "312", "311", "310")
    For Each ver In versions
        candidate = localAppData & "\Programs\Python\Python" & ver & "\pythonw.exe"
        If fso.FileExists(candidate) Then
            pyExe = candidate
            Exit For
        End If
        candidate = programFiles & "\Python" & ver & "\pythonw.exe"
        If fso.FileExists(candidate) Then
            pyExe = candidate
            Exit For
        End If
        If programFilesX86 <> "%ProgramFiles(x86)%" Then
            candidate = programFilesX86 & "\Python" & ver & "\pythonw.exe"
            If fso.FileExists(candidate) Then
                pyExe = candidate
                Exit For
            End If
        End If
        candidate = "C:\Python" & ver & "\pythonw.exe"
        If fso.FileExists(candidate) Then
            pyExe = candidate
            Exit For
        End If
    Next
End If

' 3. Fallback: buscar pythonw.exe en PATH
If pyExe = "" Then
    pathEnv = WshShell.Environment("PROCESS")("PATH")
    If pathEnv <> "" Then
        pathDirs = Split(pathEnv, ";")
        For Each pDir In pathDirs
            pDir = Trim(pDir)
            If pDir <> "" Then
                If Right(pDir, 1) = "\" Then pDir = Left(pDir, Len(pDir) - 1)
                candidate = pDir & "\pythonw.exe"
                If fso.FileExists(candidate) Then
                    pyExe = candidate
                    Exit For
                End If
            End If
        Next
    End If
End If

If pyExe = "" Then
    MsgBox "No se encontr" & ChrW(243) & " Python (pythonw.exe) en su equipo." & vbCrLf & vbCrLf & "Por favor ejecute el instalador oficial de CORVI Control de Asistencia para configurar el entorno autom" & ChrW(225) & "ticamente.", 48, "CORVI Control de Asistencia"
    WScript.Quit 1
End If

' 4. Aplicar actualizacion OTA pendiente (.pyw.new) si existe antes de iniciar
If fso.FileExists(currentDir & "\corvi_asistencia.pyw.new") Then
    On Error Resume Next
    fso.CopyFile currentDir & "\corvi_asistencia.pyw.new", currentDir & "\corvi_asistencia.pyw", True
    fso.CopyFile currentDir & "\corvi_asistencia.pyw.new", currentDir & "\corvi_asistencia.py", True
    If Err.Number = 0 Then
        fso.DeleteFile currentDir & "\corvi_asistencia.pyw.new", True
    End If
    Err.Clear
    On Error GoTo 0
End If

' 5. Seleccionar script principal (.pyw prioritario, fallback .py)
If fso.FileExists(currentDir & "\corvi_asistencia.pyw") Then
    scriptPath = currentDir & "\corvi_asistencia.pyw"
ElseIf fso.FileExists(currentDir & "\corvi_asistencia.py") Then
    scriptPath = currentDir & "\corvi_asistencia.py"
Else
    MsgBox "No se encontr" & ChrW(243) & " el archivo principal corvi_asistencia.pyw en:" & vbCrLf & currentDir & vbCrLf & vbCrLf & "Por favor ejecute el instalador oficial de CORVI.", 16, "CORVI Control de Asistencia"
    WScript.Quit 1
End If

' 6. Limpiar marcador previo de error antes de lanzar
errFile = userProfile & "\.corvi_asistencia\ultimo_error_arranque.txt"
On Error Resume Next
If fso.FileExists(errFile) Then fso.DeleteFile errFile, True
Err.Clear

' 7. Lanzar de forma silenciosa (0 = ventana oculta, False = asincrono)
WshShell.Run """" & pyExe & """ """ & scriptPath & """", 0, False
If Err.Number <> 0 Then
    Dim runErrDesc
    runErrDesc = Err.Description
    Err.Clear
    On Error GoTo 0
    MsgBox "No se pudo iniciar CORVI Control de Asistencia." & vbCrLf & "Ejecutable: " & pyExe & vbCrLf & "Detalle: " & runErrDesc & vbCrLf & vbCrLf & "Por favor ejecute el instalador oficial de CORVI.", 16, "CORVI Control de Asistencia"
    WScript.Quit 1
End If
On Error GoTo 0

' 8. Verificacion de arranque para evitar fallos silenciosos si pythonw aborta
Dim i, iniciadoOk, req, wmi, procs
iniciadoOk = False
For i = 1 To 5
    WScript.Sleep 600
    On Error Resume Next
    If fso.FileExists(errFile) Then
        Exit For
    End If
    Set req = CreateObject("WinHttp.WinHttpRequest.5.1")
    If Not req Is Nothing Then
        req.SetTimeouts 400, 400, 400, 400
        req.Open "GET", "http://127.0.0.1:8765/api/version", False
        req.Send
        If Err.Number = 0 And req.Status = 200 Then
            iniciadoOk = True
            Exit For
        End If
        Err.Clear
        req.Open "GET", "http://127.0.0.1:8766/api/version", False
        req.Send
        If Err.Number = 0 And req.Status = 200 Then
            iniciadoOk = True
            Exit For
        End If
        Err.Clear
    End If
    On Error GoTo 0
Next

If fso.FileExists(errFile) Then
    Dim ts, msgErr
    Set ts = fso.OpenTextFile(errFile, 1)
    msgErr = ts.ReadAll()
    ts.Close()
    MsgBox "CORVI Control de Asistencia no pudo iniciar:" & vbCrLf & vbCrLf & msgErr, 16, "CORVI Control de Asistencia"
    WScript.Quit 1
End If

If Not iniciadoOk Then
    Dim hayProceso
    hayProceso = False
    On Error Resume Next
    Set wmi = GetObject("winmgmts:\\.\root\cimv2")
    If Not wmi Is Nothing Then
        Set procs = wmi.ExecQuery("SELECT ProcessId FROM Win32_Process WHERE Name = 'pythonw.exe' AND CommandLine LIKE '%corvi_asistencia%'")
        If Err.Number = 0 And procs.Count > 0 Then
            hayProceso = True
        End If
    Else
        hayProceso = True
    End If
    Err.Clear
    On Error GoTo 0

    If Not hayProceso Then
        MsgBox "El motor pythonw.exe se cerr" & ChrW(243) & " inesperadamente al iniciar CORVI Control de Asistencia." & vbCrLf & vbCrLf & "Motor usado: " & pyExe & vbCrLf & "Por favor ejecute el instalador oficial de CORVI para reparar el entorno.", 48, "CORVI Control de Asistencia"
        WScript.Quit 1
    End If
End If
