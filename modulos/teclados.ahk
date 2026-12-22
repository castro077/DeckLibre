; =====================================================================
;  DeckLibre  ·  teclados.ahk
;  Deteccion del teclado botonera y del teclado principal (con el que escribes)
; =====================================================================

; =====================================================================
;  AUTOHOTINTERCEPTION
; =====================================================================
; Si AutoHotInterception.dll no carga, AutoHotkey solo muestra un error de .NET
; que no dice nada ("excepción en el destino de la invocación"). Aqui se explica.
IniciarAHI() {
    try
        return AutoHotInterception()
    catch as e {
        Registrar("No cargó AutoHotInterception.dll: " DescribirError(e))
        MsgBox("No se pudo cargar AutoHotInterception.dll, la librería que conecta DeckLibre con el driver Interception.`n`n"
            . "• Revisa si el antivirus lo bloqueó: Seguridad de Windows → Protección contra virus y amenazas → Historial de protección. Si aparece, permítelo o agrega la carpeta de DeckLibre a las exclusiones.`n"
            . "• Si no aparece ahí, vuelve a descargar el ZIP y descomprímelo en una carpeta de tu PC (no en una unidad de red).`n`n"
            . "Detalle: " DescribirError(e), APP, "Iconx")
        ExitApp
    }
}

; =====================================================================
;  DISPOSITIVOS
; =====================================================================
ResolverBotonera() {
    global gBotoneraId
    static avisado := false
    h := IniRead(CFG, "General", "BotoneraHandle", "")
    gBotoneraId := 0
    if (h != "")
        try gBotoneraId := AHI.Instance.GetDeviceIdFromHandle(false, h, 1)
    ; guardada pero no aparece: desconectada, o el driver Interception se quedo sin sus 10 espacios
    ; (no los libera al desconectar aparatos hasta que reinicias Windows)
    if (h != "" && !gBotoneraId && !avisado) {
        avisado := true
        Registrar("No encuentro la botonera (" h "): desconectada o Interception sin espacios", "AVISO")
        OSD("No encuentro tu botonera  ·  si está conectada, reinicia Windows", , "FBBF24", Chr(0xE765), 6000, true)
    } else if gBotoneraId
        avisado := false
}

ListaTeclados() {
    lista := []
    for id, d in AHI.GetDeviceList()
        if !d.IsMouse
            lista.Push({id: id, h: d.Handle})
    return lista
}

PrincipalPresente() {
    if (gPrincipalHandle = "")
        return 0
    for t in ListaTeclados()
        if (t.h = gPrincipalHandle)
            return 1
    return 0
}

; Un receptor inalambrico sigue conectado aunque el teclado este apagado: por eso
; el principal cuenta solo si escribiste en el hace poco (MINUTOS_PRINCIPAL)
RevisarPrincipal() {
    global gPrincipalPresente, gPrincipalUso
    if gCapturando
        return
    EscucharPrincipal()
    if (gPrincipalHandle = "")
        return
    if (gPrincipalPresente = -1)                 ; al abrir o recargar cuenta como usado: arranca en botonera, no en normal sin avisar
        gPrincipalUso := A_TickCount
    p := PrincipalPresente() && gPrincipalUso && A_TickCount - gPrincipalUso < MINUTOS_PRINCIPAL * 60000
    if (p = gPrincipalPresente)
        return
    primera := (gPrincipalPresente = -1)
    gPrincipalPresente := p
    if !primera {
        ResolverBotonera()        ; por si los IDs se movieron al conectar/desconectar
        AplicarSuscripciones()
    }
    if gAuto
        SetModo(p ? "botonera" : "normal", !primera)
    ActualizarEstadoGui()
}

; El principal se escucha sin bloquear nada (solo para saber cuando lo usas), y solo con el modo automatico
EscucharPrincipal(forzar := false) {
    static id := 0
    nuevo := 0
    if (gAuto && gPrincipalHandle != "")
        try nuevo := AHI.Instance.GetDeviceIdFromHandle(false, gPrincipalHandle, 1)
    if (nuevo = id && !forzar)
        return
    if id
        try AHI.UnsubscribeKeyboard(id)
    id := nuevo
    if id
        try AHI.SubscribeKeyboard(id, false, PrincipalUsado)
}

PrincipalUsado(code, state) {
    global gPrincipalUso
    gPrincipalUso := A_TickCount
    if (gPrincipalPresente = 0)                  ; volviste a escribir en el: de vuelta a modo botonera al momento
        SetTimer(RevisarPrincipalUnaVez, -1)
}

; Pide presionar una tecla y detecta de que teclado vino
DetectarTeclado(cual, alTerminar := 0) {
    global gCapturando, gDetect
    gCapturando := true
    AplicarSuscripciones()   ; con gCapturando = true solo quita todo
    ids := []
    for t in ListaTeclados() {
        try {
            AHI.SubscribeKeyboard(t.id, false, DetectCb.Bind(t.id, t.h, cual))
            ids.Push(t.id)
        }
    }
    gDetect := {ids: ids, hecho: false, fin: alTerminar}
    ToolTip("Presiona cualquier tecla del teclado " (cual = "botonera" ? "BOTONERA (el que usarás para las acciones)" : "PRINCIPAL (con el que escribes)") "...`n(tienes 10 segundos)")
    SetTimer(DetectTimeout, -10000)
}

DetectCb(id, handle, cual, code, state) {
    if (!gDetect || gDetect.hecho)
        return
    gDetect.hecho := true
    SetTimer(DetectFin.Bind(id, handle, cual), -1)
}

DetectSoltar() {
    global gCapturando
    for i in gDetect.ids
        try AHI.UnsubscribeKeyboard(i)
    SetTimer(DetectTimeout, 0)
    ToolTip()
    gCapturando := false
    EscucharPrincipal(true)                      ; quitar todo tambien quito la escucha del principal
}

DetectFin(id, handle, cual) {
    global gBotoneraId, gPrincipalHandle, gPrincipalPresente
    DetectSoltar()
    if (cual = "botonera") {
        gBotoneraId := id
        IniWrite(handle, CFG, "General", "BotoneraHandle")
        if (handle = gPrincipalHandle)
            gPrincipalHandle := ""
    } else {
        if (id = gBotoneraId) {
            MsgBox("Esa tecla vino del teclado botonera, no del principal. Intenta de nuevo.", APP, "Icon!")
        } else {
            gPrincipalHandle := handle
            gPrincipalPresente := -1
        }
    }
    GuardarConfig()
    AplicarSuscripciones()
    RevisarPrincipal()
    LlenarDispositivos()
    ActualizarEstadoGui()
    if gDetect.fin
        gDetect.fin.Call()
}

DetectTimeout() {
    DetectSoltar()
    AplicarSuscripciones()
    OSD("No se detectó ninguna tecla", , "FBBF24", Chr(0xE765))
}

; Windows avisa cuando se conecta o desconecta un dispositivo (DBT_DEVNODES_CHANGED = 7).
; Asi no hay que revisar a cada rato (antes era cada 3 segundos).
AlCambiarDispositivos(wParam, *) {
    if (wParam = 7) {
        SetTimer(RevisarDispositivos, -1500)
        SetTimer(BtRefrescar, -2500)         ; tal vez conectaste unos audifonos
    }
}

; El PC desperto (PBT_APMRESUMEAUTOMATIC): Windows pudo volver a conectar los teclados
AlDespertar(wParam, *) {
    if (wParam = 0x12)
        SetTimer(RevisarDispositivos, -3000)
}

; Al reconectarse, la botonera puede quedar con otro ID de Interception
RevisarDispositivos() {
    if gCapturando
        return
    antes := gBotoneraId
    ResolverBotonera()
    if (gBotoneraId != antes)
        AplicarSuscripciones()
    RevisarPrincipal()
}

RevisarPrincipalUnaVez() => RevisarPrincipal()
