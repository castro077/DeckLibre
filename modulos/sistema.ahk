; =====================================================================
;  DeckLibre  ·  sistema.ahk
;  Bandeja, inicio con Windows como administrador y aviso de bateria
; =====================================================================

; =====================================================================
;  BANDEJA
; =====================================================================
ConfigurarTray() {
    A_TrayMenu.Delete()
    A_TrayMenu.Add("Configurar...", AbrirConfig)
    A_TrayMenu.Add("Modo botonera  (Ctrl+Alt+F12)", AlternarModo)
    A_TrayMenu.Add()
    A_TrayMenu.Add("Hoja de teclas", HojaMenu)
    A_TrayMenu.Add("Monitor de recursos", AlternarRecursosMenu)
    A_TrayMenu.Add("Widgets", MenuWidgets())
    A_TrayMenu.Add("Identificar pantallas", IdentificarPantallas)
    A_TrayMenu.Add("Historial del portapapeles", MostrarHistorial)
    A_TrayMenu.Add("Guardar espacio de trabajo...", GuardarEspacioMenu)
    A_TrayMenu.Add("Carpeta de sonidos", AbrirCarpetaSonidos)
    A_TrayMenu.Add()
    A_TrayMenu.Add("Respaldos...", AbrirRespaldos)
    A_TrayMenu.Add("Registro de errores", AbrirRegistro)
    A_TrayMenu.Add("Diagnóstico de audio", AbrirDiagnostico)
    A_TrayMenu.Add("Diagnóstico de recursos", (*) => Run(DiagnosticoRecursos()))
    A_TrayMenu.Add()
    A_TrayMenu.Add("Iniciar con Windows (admin)", AlternarInicio)
    if A_IsAdmin {
        A_TrayMenu.Add("Ejecutando como administrador", (*) => 0)
        A_TrayMenu.Disable("Ejecutando como administrador")
    } else
        A_TrayMenu.Add("Reiniciar como administrador", ReiniciarAdmin)
    A_TrayMenu.Add("Recargar", (*) => Reload())
    A_TrayMenu.Add("Salir", (*) => ExitApp())
    A_TrayMenu.Default := "Configurar..."
    ActualizarCheckInicio()
    ActualizarTray()
    OnMessage(0x404, AlIconoBandeja)       ; clic en el icono: el panel propio (Shift + clic: este menu de Windows)
}

; =====================================================================
;  PANEL DE LA BANDEJA (con el diseno "Tecla", en vez del menu gris)
; =====================================================================
AlIconoBandeja(wParam, lParam, *) {
    switch lParam & 0xFFFF {
        case 0x202, 0x205:                     ; clic izquierdo o derecho
            if GetKeyState("Shift")
                return
            SetTimer(MostrarPanelBandeja, -1)
            return 1
        case 0x203:                            ; doble clic: la configuracion
            SetTimer(AbrirConfig, -1)
            return 1
    }
}

; "Teclado de la laptop lista como botonera. Receptor ... conectado."
EstadoTeclados() {
    h := IniRead(CFG, "General", "BotoneraHandle", "")
    lap := (h = "") ? "Todavía no elegiste botonera." : gBotoneraId ? NombreTeclado(h) " es tu botonera." : "No encuentro tu botonera: si está conectada, reinicia Windows."
    ext := (gPrincipalHandle = "") ? "" : " " NombreTeclado(gPrincipalHandle) (PrincipalPresente() ? " conectado." : " no está conectado.")
    return lap ext
}

MostrarPanelBandeja() {
    static g := 0
    if g
        try g.Destroy()
    W := 336, x0 := 18
    g := Gui("+AlwaysOnTop -Caption +ToolWindow", "DeckLibre")
    g.BackColor := C_BG, g.MarginX := x0, g.MarginY := 16
    cerrar := (*) => (g ? (g.Destroy(), g := 0) : 0)
    hacer(fn, *) {                             ; cierra el panel y despues hace lo del boton
        cerrar()
        SetTimer(fn, -1)
    }
    g.OnEvent("Escape", cerrar)

    g.SetFont("s16 w600 c" C_TXT, FUENTE)
    g.Add("Text", Format("x{} y14 w150 Background{}", x0, C_BG), "DeckLibre")
    for i, m in [["botonera", "Botonera"], ["normal", "Normal"]] {   ; el interruptor del modo, como en la configuracion
        on := (gModo = m[1]), sx := W - x0 - 152 + (i - 1) * 77
        g.SetFont("s9 w600 c" (on ? C_SOBREACC : C_KEYTXT), FUENTE)
        c := g.Add("Text", Format("x{} y16 w75 h28 +0x200 +0x80 Center Background{}", sx, on ? C_ACC : C_KEY), m[2])
        g.Add("Text", Format("x{} y44 w75 h3 Background{}", sx, on ? "9F9A8E" : C_CANTO))
        c.OnEvent("Click", ((modo, *) => (SetModo(modo), SetTimer(MostrarPanelBandeja, -1))).Bind(m[1]))
    }
    g.SetFont("s10 w400 c" C_MUTED, FUENTE)
    g.Add("Text", Format("x{} y58 w{} Background{}", x0, W - 2 * x0, C_BG), EstadoTeclados())

    ; lo que mas se usa, en teclas grandes (3 por fila)
    teclas := [[0xE713, "Configurar", AbrirConfig], [0xE765, "Hoja de teclas", HojaMenu], [0xE9D9, "Recursos", AlternarRecursosMenu]
        , [0xECA5, "Widgets", (*) => MenuWidgets().Show()], [0xE77F, "Portapapeles", MostrarHistorial], [0xE7F4, "Pantallas", IdentificarPantallas]]
    tw := (W - 2 * x0 - 16) // 3
    for i, t in teclas {
        tx := x0 + Mod(i - 1, 3) * (tw + 8), ty := 104 + ((i - 1) // 3) * 80
        g.SetFont("s16 w400 c" C_TXT, "Segoe MDL2 Assets")
        a := g.Add("Text", Format("x{} y{} w{} h38 +0x201 +0x80 Center Background{}", tx, ty, tw, C_KEY), Chr(t[1]))
        g.SetFont("s9 w600 c" C_TXT, FUENTE)
        b := g.Add("Text", Format("x{} y{} w{} h28 +0x80 Center Background{}", tx, ty + 38, tw, C_KEY), t[2])
        g.Add("Text", Format("x{} y{} w{} h4 Background{}", tx, ty + 66, tw, C_CANTO))
        for c in [a, b]
            c.OnEvent("Click", hacer.Bind(t[3]))
    }

    ; lo demas, en filas sencillas
    y := 272
    g.Add("Text", Format("x{} y{} w{} h1 Background{}", x0, y, W - 2 * x0, C_LINE))
    filas := [["Guardar espacio de trabajo…", GuardarEspacioMenu], ["Carpeta de sonidos", AbrirCarpetaSonidos]
        , ["Respaldos de la configuración", AbrirRespaldos], ["Registro de errores", AbrirRegistro]
        , ["Diagnóstico de audio", AbrirDiagnostico], ["Diagnóstico de recursos", (*) => Run(DiagnosticoRecursos())]
        , [(gInicioWindows ? "Iniciar con Windows: sí" : "Iniciar con Windows: no"), AlternarInicio]]
    if !A_IsAdmin
        filas.Push(["Reiniciar como administrador", ReiniciarAdmin])
    g.SetFont("s10 w400 c" C_TXT, FUENTE)
    y += 8
    for f in filas {
        c := g.Add("Text", Format("x{} y{} w{} h30 +0x200 Background{}", x0 - 8, y, W - 2 * x0 + 16, C_BG), "  " f[1])
        c.OnEvent("Click", hacer.Bind(f[2]))
        gHoverMap[c.Hwnd] := {c: c, bg: C_BG, fg: C_TXT, hov: "2A2B30"}
        y += 30
    }
    y += 10
    g.SetFont("s10 w600", FUENTE)
    Boton(g, Format("x{} y{} w{} h34", x0, y, (W - 2 * x0 - 8) // 2), "Recargar", hacer.Bind((*) => Reload()))
    Boton(g, Format("x{} y{} w{} h34", x0 + (W - 2 * x0 + 8) // 2, y, (W - 2 * x0 - 8) // 2), "Salir", hacer.Bind((*) => ExitApp()))
    H := y + 34 + 3 + 16

    ; al lado del reloj, sobre la barra de tareas; se cierra al hacer clic afuera
    MonitorGetWorkArea(MonitorGetPrimary(), &l, &t, &r, &b)
    esc := A_ScreenDPI / 96
    g.Show(Format("x{} y{} w{} h{}", r - Round((W + 12) * esc), b - Round((H + 12) * esc), W, H))
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", g.Hwnd, "UInt", 33, "Int*", 2, "UInt", 4)   ; esquinas redondas (Windows 11)
    static escuchando := false
    if !escuchando {                           ; una sola vez: el resaltado al pasar el mouse y cerrar al hacer clic afuera
        escuchando := true
        OnMessage(0x200, AlMoverMouse)
        OnMessage(0x6, PanelBandejaFoco)
    }
    PanelBandejaFoco(wParam, lParam, msg, hwnd) {
        try {                                  ; (al salir de DeckLibre el panel ya no existe)
            if (g && hwnd = g.Hwnd && !(wParam & 0xFFFF))
                SetTimer(cerrar, -1)
        }
    }
}

ActualizarTray() {
    A_IconTip := "DeckLibre - " (gModo = "botonera" ? "Modo botonera" : "Modo normal")
    if (gModo = "botonera")
        A_TrayMenu.Check("Modo botonera  (Ctrl+Alt+F12)")
    else
        A_TrayMenu.Uncheck("Modo botonera  (Ctrl+Alt+F12)")
    ico := A_ScriptDir "\iconos\" (gModo = "botonera" ? "botonera.ico" : "normal.ico")
    if FileExist(ico)
        try TraySetIcon(ico)
}

; =====================================================================
;  INICIO CON WINDOWS COMO ADMINISTRADOR (tarea programada)
;  Asi funciona tambien con programas abiertos como admin, sin que
;  Windows pregunte cada vez que prendes el PC.
; =====================================================================
TareaExiste() => RunWait(A_ComSpec ' /c schtasks /Query /TN "DeckLibre" >nul 2>&1', , "Hide") = 0

XmlEsc(s) => StrReplace(StrReplace(StrReplace(StrReplace(s, "&", "&amp;"), "<", "&lt;"), ">", "&gt;"), '"', "&quot;")

ArmarXmlTarea() {
    usuario := XmlEsc(EnvGet("USERDOMAIN") "\" A_UserName)
    xml := '<?xml version="1.0" encoding="UTF-16"?>`n'
        . '<Task version="1.2" xmlns="http://schemas.microsoft.com/windows/2004/02/mit/task">`n'
        . '  <RegistrationInfo><Description>Inicia DeckLibre con permisos de administrador</Description></RegistrationInfo>`n'
        . '  <Triggers><LogonTrigger><Enabled>true</Enabled><UserId>' usuario '</UserId><Delay>PT5S</Delay></LogonTrigger></Triggers>`n'
        . '  <Principals><Principal id="Author"><UserId>' usuario '</UserId><LogonType>InteractiveToken</LogonType><RunLevel>HighestAvailable</RunLevel></Principal></Principals>`n'
        . '  <Settings><MultipleInstancesPolicy>IgnoreNew</MultipleInstancesPolicy><DisallowStartIfOnBatteries>false</DisallowStartIfOnBatteries><StopIfGoingOnBatteries>false</StopIfGoingOnBatteries><AllowHardTerminate>true</AllowHardTerminate><AllowStartOnDemand>true</AllowStartOnDemand><Enabled>true</Enabled><ExecutionTimeLimit>PT0S</ExecutionTimeLimit><Priority>7</Priority></Settings>`n'
        . '  <Actions Context="Author"><Exec><Command>' XmlEsc(A_AhkPath) '</Command><Arguments>' XmlEsc('"' A_ScriptFullPath '"') '</Arguments><WorkingDirectory>' XmlEsc(A_ScriptDir) '</WorkingDirectory></Exec></Actions>`n'
        . '</Task>'
    return xml
}

AlternarInicio(*) {
    lnk := A_Startup "\DeckLibre.lnk"
    try {
        if TareaExiste() {
            RunWait('*RunAs schtasks.exe /Delete /TN "DeckLibre" /F', , "Hide")
            if FileExist(lnk)
                FileDelete(lnk)
            OSD("Ya no inicia con Windows", , "FBBF24", Chr(0xE7E8))
        } else {                           ; (si habia el acceso directo viejo, se cambia por la tarea)
            archivo := A_Temp "\DeckLibre_tarea.xml"
            try FileDelete(archivo)
            FileAppend(ArmarXmlTarea(), archivo, "UTF-16")
            RunWait('*RunAs schtasks.exe /Create /TN "DeckLibre" /XML "' archivo '" /F', , "Hide")
            try FileDelete(archivo)
            if TareaExiste()
                OSD("Inicia con Windows como administrador", , "4ADE80", Chr(0xE7E8))
            else
                OSD("No se pudo crear el inicio automático", , "F87171", Chr(0xE783))
        }
    } catch as e {
        Registrar("Inicio con Windows: " DescribirError(e), "AVISO")
        OSD("Cancelado", , "FBBF24", Chr(0xE7E8))
    }
    ActualizarCheckInicio()
}

ActualizarCheckInicio() {
    global gInicioWindows := TareaExiste() || FileExist(A_Startup "\DeckLibre.lnk")
    if gInicioWindows
        A_TrayMenu.Check("Iniciar con Windows (admin)")
    else
        A_TrayMenu.Uncheck("Iniciar con Windows (admin)")
}

ReiniciarAdmin(*) {
    try
        Run('*RunAs "' A_AhkPath '" /restart "' A_ScriptFullPath '"')
    catch
        return
    ExitApp()
}

; =====================================================================
;  AVISO DE BATERIA BAJA (revisa cada minuto)
; =====================================================================
RevisarBateria() {
    global gBatAviso
    if !gBateria
        return
    try BtRevisarBateria()                 ; audifonos y parlantes Bluetooth
    sps := Buffer(12, 0)
    if !DllCall("GetSystemPowerStatus", "Ptr", sps)
        return
    ac := NumGet(sps, 0, "UChar"), p := NumGet(sps, 2, "UChar")
    if (p = 255 || ac = 1) {               ; sin bateria o cargando
        gBatAviso := 0
        return
    }
    if (p <= 10 && gBatAviso < 2) {
        gBatAviso := 2
        SoundBeep(500, 150)
        OSD("Batería muy baja  ·  conecta el cargador", p, "F87171", Chr(0xE7BA), 6000, true)
    } else if (p <= 20 && gBatAviso < 1) {
        gBatAviso := 1
        OSD("Batería baja", p, "FBBF24", Chr(0xE7BA), 4500, true)
    } else if (p > 25) {
        gBatAviso := 0
    }
}

; =====================================================================
;  BRILLO DE LA PANTALLA DE LA LAPTOP (WMI)
;  Solo funciona con la pantalla integrada; los monitores externos no
;  dejan cambiar el brillo desde Windows de esta forma.
; =====================================================================
Brillo(cambio) {
    static wmi := 0
    if !wmi
        wmi := ComObjGet("winmgmts:\\.\root\WMI")
    actual := ""
    try {
        for mon in wmi.ExecQuery("SELECT CurrentBrightness FROM WmiMonitorBrightness WHERE Active=TRUE")
            actual := mon.CurrentBrightness
    }
    if (actual = "") {
        OSD("Esta pantalla no deja cambiar el brillo", , "FBBF24", Chr(0xE706))
        return
    }
    c := Trim(cambio)
    if (c = "")
        c := "+10"
    primero := SubStr(c, 1, 1)
    nuevo := (primero = "+" || primero = "-") ? actual + Number(c) : Number(c)
    nuevo := Max(0, Min(100, Round(nuevo)))
    for mon in wmi.ExecQuery("SELECT * FROM WmiMonitorBrightnessMethods WHERE Active=TRUE")
        mon.WmiSetBrightness(0, nuevo)
    OSD("Brillo", nuevo, "FBBF24", Chr(0xE706))
}
