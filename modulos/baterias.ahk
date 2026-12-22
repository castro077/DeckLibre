; =====================================================================
;  DeckLibre  ·  baterias.ahk
;  Bateria de teclados, mouse y controles con receptor USB de 2.4 GHz.
;  Windows no la da: cada marca la manda en su propio formato. Se prueba,
;  en orden:
;   1. Controles tipo Xbox (XInput), de cualquier marca.
;   2. El reporte de bateria estandar de USB (HID), de cualquier marca.
;   3. El formato de la familia del chip del receptor:
;      - Compx (VID 3554): Redragon, Aula, ATK, VXE, VGN, Lamzu, MCHOSE...
;      - Logitech (VID 046D): Unifying, Lightspeed y Bolt (HID++ 2.0).
;      - Razer (VID 1532): mouse con receptor HyperSpeed.
;  Solo se mandan preguntas de lectura que usan los programas de cada marca
;  y proyectos abiertos (HaloBattery, Solaar, OpenRazer); nunca se cambia
;  nada del aparato.
; =====================================================================

; Deja en cada receptor solo lo que el aparato contesto de verdad:
;   d.contesta  true = contesto la ultima vez, false = no contesto (dormido o
;               apagado), "" = marca que no se sabe preguntar
;   d.bat       la ultima bateria que dio {n: 0-100, t: texto}, o "" si nunca
;   d.batHace   hace cuantos ms la dio
; Las preguntas devuelven {n, t} (contesto; n = "" si no dio bateria),
; 0 (no contesto) o "" (no se sabe preguntarle).
RecBaterias(recs) {
    static memo := Map()                     ; hex -> lo ultimo que contesto
    xin := XInputControles()
    for d in recs {
        d.bat := "", d.batHace := 0, d.contesta := ""
        if !RegExMatch(d.hex, "i)VID_(\w{4})&PID_\w{4}", &v)
            continue
        if !memo.Has(d.hex) {
            memo[d.hex] := m := {bat: "", leida: 0, contesta: "", cuando: 0, xinput: false, mando: false}
            for c in HidColecciones(v[0]) {
                m.xinput := m.xinput || InStr(c.ruta, "&IG_")   ; receptor de control tipo Xbox
                m.mando := m.mando || InStr(c.ruta, "&IG_") || (c.pag = 1 && (c.uso = 4 || c.uso = 5))   ; joystick o gamepad
            }
        }
        m := memo[d.hex], desde := A_TickCount - m.cuando, uso := RecUltimoUso(d)
        ; XInput es instantaneo: siempre. Los demas tardan: cada 2 min, o antes si
        ; no contesto y lo usaste despues (se habia dormido y ya desperto)
        if (m.xinput || !m.cuando || desde >= 120000 || (m.contesta = false && desde >= 15000 && uso != "" && uso < desde)) {
            m.cuando := A_TickCount, r := ""
            if m.xinput
                r := xin.Length ? xin.RemoveAt(1) : 0   ; shortcut: con varios controles se reparten en orden; Windows no dice cual va con cual receptor
            else if (d.tipo = "control" && !m.mando)
                r := 0                        ; receptor de control sin parte de control: el control no esta enlazado (asi queda el ShanWan 2563:0575 con el control apagado)
            else
                try r := RecPreguntar(v[1], v[0])
            m.contesta := IsObject(r) ? true : (r = "") ? "" : false
            if (IsObject(r) && r.n != "")
                m.bat := r, m.leida := A_TickCount
        }
        d.bat := m.bat, d.batHace := A_TickCount - m.leida, d.contesta := m.contesta
    }
}

RecPreguntar(vid, vidpid) {
    cols := HidColecciones(vidpid)
    if IsObject(r := HidBateria(cols))
        return r
    switch vid, false {
        case "3554": return CompxBateria(cols)
        case "046D": return LogiBateria(cols)
        case "1532": return RazerBateria(cols)
    }
    return ""
}

; ---------------- 1. Controles tipo Xbox ----------------
; Uno por cada control prendido. XInput da 4 niveles, no un porcentaje, y
; solo si el control dice que va con pilas: muchos receptores genericos dicen
; "por cable" y ahi no hay bateria que mostrar.
XInputControles() {
    static lib := DllCall("LoadLibrary", "Str", "xinput1_4", "Ptr")
    out := [], st := Buffer(16, 0), b := Buffer(2, 0)
    loop 4 {
        if DllCall("xinput1_4\XInputGetState", "UInt", A_Index - 1, "Ptr", st, "UInt")
            continue                          ; no hay control prendido en ese puesto
        bat := {n: "", t: ""}
        if !DllCall("xinput1_4\XInputGetBatteryInformation", "UInt", A_Index - 1, "UChar", 0, "Ptr", b, "UInt") {
            tipo := NumGet(b, 0, "UChar"), nivel := Min(NumGet(b, 1, "UChar"), 3)
            if (tipo = 2 || tipo = 3)         ; pilas o recargable (1 = por cable, 0xFF = no lo dice)
                bat := {n: [5, 30, 65, 100][nivel + 1], t: ["Vacía", "Baja", "Media", "Llena"][nivel + 1]}
        }
        out.Push(bat)
    }
    return out
}

; ---------------- Las partes (colecciones HID) de un receptor ----------------
; [{ruta, pag, uso, inLen, outLen, featLen}] de las colecciones con ese VID_xxxx&PID_xxxx
HidColecciones(vidpid) {
    static lib := DllCall("LoadLibrary", "Str", "hid", "Ptr")
    static guid := GuidBuf("{4D1E55B2-F16F-11CF-88CB-001111000030}")   ; GUID_DEVINTERFACE_HID
    out := [], largo := 0
    if DllCall("cfgmgr32\CM_Get_Device_Interface_List_SizeW", "UInt*", &largo, "Ptr", guid, "Ptr", 0, "UInt", 0)
        return out
    lista := Buffer(largo * 2, 0)
    if DllCall("cfgmgr32\CM_Get_Device_Interface_ListW", "Ptr", guid, "Ptr", 0, "Ptr", lista, "UInt", largo, "UInt", 0)
        return out
    p := lista.Ptr
    while (ruta := StrGet(p, "UTF-16")) != "" {
        p += (StrLen(ruta) + 1) * 2
        if !InStr(ruta, vidpid)
            continue
        h := DllCall("CreateFileW", "WStr", ruta, "UInt", 0, "UInt", 3, "Ptr", 0, "UInt", 3, "UInt", 0, "Ptr", 0, "Ptr")   ; solo consultar
        if (h = -1)
            continue
        pp := 0
        if DllCall("hid\HidD_GetPreparsedData", "Ptr", h, "Ptr*", &pp) {
            caps := Buffer(64, 0)             ; HIDP_CAPS
            DllCall("hid\HidP_GetCaps", "Ptr", pp, "Ptr", caps)
            out.Push({ruta: ruta, uso: NumGet(caps, 0, "UShort"), pag: NumGet(caps, 2, "UShort")
                , inLen: NumGet(caps, 4, "UShort"), outLen: NumGet(caps, 6, "UShort"), featLen: NumGet(caps, 8, "UShort")})
            DllCall("hid\HidD_FreePreparsedData", "Ptr", pp)
        }
        DllCall("CloseHandle", "Ptr", h)
    }
    return out
}

; Abre una coleccion para leer y escribir; las de teclado y mouse las tiene
; Windows y solo dejan consultar (acceso 0)
HidAbrir(ruta, asincrono := false) {
    f := asincrono ? 0x40000000 : 0           ; FILE_FLAG_OVERLAPPED
    h := DllCall("CreateFileW", "WStr", ruta, "UInt", 0xC0000000, "UInt", 3, "Ptr", 0, "UInt", 3, "UInt", f, "Ptr", 0, "Ptr")
    if (h = -1)
        h := DllCall("CreateFileW", "WStr", ruta, "UInt", 0, "UInt", 3, "Ptr", 0, "UInt", 3, "UInt", f, "Ptr", 0, "Ptr")
    return h
}

; Manda un reporte de salida y espera la respuesta que cumpla esRespuesta(buf),
; hasta `espera` ms. Devuelve el Buffer de la respuesta o "".
HidPreguntar(ruta, pedido, largoIn, esRespuesta, espera := 300) {
    h := DllCall("CreateFileW", "WStr", ruta, "UInt", 0xC0000000, "UInt", 3, "Ptr", 0, "UInt", 3, "UInt", 0x40000000, "Ptr", 0, "Ptr")
    if (h = -1)
        return ""
    ev := DllCall("CreateEventW", "Ptr", 0, "Int", 1, "Int", 0, "Ptr", 0, "Ptr")
    ov := Buffer(A_PtrSize = 8 ? 32 : 20, 0)  ; OVERLAPPED
    NumPut("Ptr", ev, ov, A_PtrSize = 8 ? 24 : 16)
    fin := A_TickCount + espera, resp := ""
    if HidEsperar(h, ov, ev, DllCall("WriteFile", "Ptr", h, "Ptr", pedido, "UInt", pedido.Size, "Ptr", 0, "Ptr", ov), fin) {
        buf := Buffer(largoIn, 0)
        while (A_TickCount < fin) {           ; el receptor tambien manda otros avisos: se ignoran
            DllCall("ResetEvent", "Ptr", ev)
            if !HidEsperar(h, ov, ev, DllCall("ReadFile", "Ptr", h, "Ptr", buf, "UInt", largoIn, "Ptr", 0, "Ptr", ov), fin)
                break
            if esRespuesta(buf) {
                resp := buf
                break
            }
        }
    }
    DllCall("CloseHandle", "Ptr", ev)
    DllCall("CloseHandle", "Ptr", h)
    return resp
}

; Espera a que termine una lectura o escritura; si se pasa del tiempo la cancela.
; Espera con Sleep para que las teclas de la botonera sigan andando mientras tanto.
HidEsperar(h, ov, ev, ok, fin) {
    if (!ok && A_LastError != 997)           ; 997 = ERROR_IO_PENDING
        return false
    n := 0
    while (DllCall("WaitForSingleObject", "Ptr", ev, "UInt", 0) && A_TickCount < fin)
        Sleep(10)
    if DllCall("WaitForSingleObject", "Ptr", ev, "UInt", 0) {
        DllCall("CancelIoEx", "Ptr", h, "Ptr", ov)
        DllCall("GetOverlappedResult", "Ptr", h, "Ptr", ov, "UInt*", &n, "Int", true)   ; hasta que Windows suelte el buffer
        return false
    }
    return DllCall("GetOverlappedResult", "Ptr", h, "Ptr", ov, "UInt*", &n, "Int", false)
}

SumaBytes(b, hasta) {
    s := 0
    loop hasta
        s += NumGet(b, A_Index - 1, "UChar")
    return s & 0xFF
}

; ---------------- 2. Reporte de bateria estandar de USB ----------------
HidBateria(cols) {
    for c in cols
        if (c.inLen || c.featLen) && (n := HidLeerBateria(c.ruta)) != ""
            return {n: n, t: n "%"}
    return ""
}

; % de bateria de una coleccion HID, o "" si no la declara o no responde.
; Busca Battery Strength (pagina 0x06, uso 0x20) y AbsoluteStateOfCharge
; (pagina 0x85, uso 0x65), primero como feature y luego como input. Solo lee.
HidLeerBateria(ruta) {
    h := HidAbrir(ruta)
    if (h = -1)
        return ""
    pp := 0, n := ""
    if DllCall("hid\HidD_GetPreparsedData", "Ptr", h, "Ptr*", &pp) {
        caps := Buffer(64, 0)                 ; HIDP_CAPS
        DllCall("hid\HidP_GetCaps", "Ptr", pp, "Ptr", caps)
        for tipo in [2, 0] {                  ; 2 = feature, 0 = input
            cuantos := NumGet(caps, tipo = 2 ? 60 : 48, "UShort"), largo := NumGet(caps, tipo = 2 ? 8 : 4, "UShort")
            if (!cuantos || !largo)
                continue
            vc := Buffer(72 * cuantos, 0)     ; HIDP_VALUE_CAPS
            if (DllCall("hid\HidP_GetValueCaps", "Int", tipo, "Ptr", vc, "UShort*", &cuantos, "Ptr", pp) != 0x110000)
                continue
            loop cuantos {
                o := (A_Index - 1) * 72
                pag := NumGet(vc, o, "UShort"), uso := NumGet(vc, o + 56, "UShort")
                if (NumGet(vc, o + 12, "UChar") || !((pag = 0x06 && uso = 0x20) || (pag = 0x85 && uso = 0x65)))
                    continue
                rep := Buffer(largo, 0)
                NumPut("UChar", NumGet(vc, o + 2, "UChar"), rep)   ; el primer byte es el numero de reporte
                if !DllCall("hid\" (tipo = 2 ? "HidD_GetFeature" : "HidD_GetInputReport"), "Ptr", h, "Ptr", rep, "UInt", largo)
                    continue
                v := 0
                if (DllCall("hid\HidP_GetUsageValue", "Int", tipo, "UShort", pag, "UShort", NumGet(vc, o + 6, "UShort"), "UShort", uso, "UInt*", &v, "Ptr", pp, "Ptr", rep, "UInt", largo) != 0x110000)
                    continue
                mn := NumGet(vc, o + 40, "Int"), mx := NumGet(vc, o + 44, "Int")
                n := Max(0, Min(100, Round(mx > mn ? (v - mn) * 100 / (mx - mn) : v)))
                break 2
            }
        }
        DllCall("hid\HidD_FreePreparsedData", "Ptr", pp)
    }
    DllCall("CloseHandle", "Ptr", h)
    return n
}

; ---------------- 3a. Compx (VID 3554): Redragon, Aula, ATK, VXE... ----------------
; Hablan por la coleccion del fabricante FF02/0002. Hay dos formatos y se
; reconocen por el largo del reporte de salida:
;   20 bytes: pide 13 4A 00.. 5D; contesta 13 4A .. con el % en el byte 5 y
;             el estado en el 6 (0x10 = con cable). Suma de los 19 primeros en el 19.
;   17 bytes: pide 08 04 00.. 49; contesta 08 04 .. con el % en el byte 6 y el
;             cable en el 7. Byte 16 = 0x55 menos la suma de los 16 primeros.
CompxBateria(cols) {
    pregunto := false
    for c in cols {
        if (c.pag != 0xFF02 || c.uso != 2)
            continue
        if (c.outLen = 20) {
            pedido := Buffer(20, 0)
            NumPut("UChar", 0x13, "UChar", 0x4A, pedido)
            NumPut("UChar", 0x5D, pedido, 19)
            esta := (b) => NumGet(b, 0, "UChar") = 0x13 && (NumGet(b, 1, "UChar") & 0x7F) = 0x4A && SumaBytes(b, 19) = NumGet(b, 19, "UChar")
            pos := 5, cable := (r) => NumGet(r, 6, "UChar") = 0x10
        } else if (c.outLen = 17) {
            pedido := Buffer(17, 0)
            NumPut("UChar", 0x08, "UChar", 0x04, pedido)
            NumPut("UChar", 0x49, pedido, 16)
            esta := (b) => NumGet(b, 0, "UChar") = 0x08 && NumGet(b, 1, "UChar") = 0x04 && ((0x55 - SumaBytes(b, 16)) & 0xFF) = NumGet(b, 16, "UChar")
            pos := 6, cable := (r) => NumGet(r, 7, "UChar") = 1
        } else
            continue
        pregunto := true
        loop 2 {                              ; tarda hasta 1 s y a veces no contesta la primera; dormido no contesta
            if !(r := HidPreguntar(c.ruta, pedido, Max(c.inLen, pedido.Size), esta, 1500))
                continue
            if cable(r)                       ; con cable siempre dice 100: no es la bateria real
                return {n: "", t: ""}
            n := NumGet(r, pos, "UChar")
            return (n >= 1 && n <= 100) ? {n: n, t: n "%"} : {n: "", t: ""}
        }
    }
    return pregunto ? 0 : ""
}

; ---------------- 3b. Logitech: HID++ 2.0 ----------------
; Por la coleccion larga FF00/0002 (reportes 0x11 de 20 bytes): a cada puesto
; del receptor (1-6) se le pregunta en que numero tiene la funcion de bateria
; (1004 unificada, 1000 por niveles o 1001 por voltaje) y luego se le pide.
; Con varios aparatos en el mismo receptor muestra el que tiene menos.
LogiBateria(cols) {
    for c in cols {
        if (c.pag != 0xFF00 || c.uso != 2 || c.outLen != 20)
            continue
        mejor := 0                            ; 0 = ningun puesto contesto
        for dev in [1, 2, 3, 4, 5, 6] {
            b := LogiNivel(c.ruta, dev)
            if IsObject(b) && (!IsObject(mejor) || mejor.n = "" || (b.n != "" && b.n < mejor.n))
                mejor := b
        }
        return mejor
    }
    return ""
}

; {n, t} si contesto (n = "" si no da bateria), 0 si no contesto
LogiNivel(ruta, dev) {
    for f in [0x1004, 0x1000, 0x1001] {
        r := LogiLlamar(ruta, dev, 0, 0, f >> 8, f & 0xFF)   ; Root.getFeature
        if (r = "")
            return 0                          ; puesto vacio, apagado o dormido
        if !(idx := NumGet(r, 4, "UChar"))
            continue                          ; no tiene esa funcion
        if ((r := LogiLlamar(ruta, dev, idx, f = 0x1004 ? 1 : 0)) = "")
            return 0
        p0 := NumGet(r, 4, "UChar"), p1 := NumGet(r, 5, "UChar")
        if (f = 0x1004)                       ; % o, si no lo da, el nivel en banderas
            n := p0 ? p0 : (p1 & 8) ? 100 : (p1 & 4) ? 50 : (p1 & 2) ? 20 : (p1 & 1) ? 5 : ""
        else if (f = 0x1000)
            n := p0 ? p0 : ""
        else
            n := LogiVoltaje((p0 << 8) | p1)
        return {n: n, t: (n = "") ? "" : n "%"}
    }
    return {n: "", t: ""}                     ; contesto pero no tiene funcion de bateria
}

; Una llamada HID++ 2.0; devuelve la respuesta o "" si no contesta o da error
LogiLlamar(ruta, dev, idx, func, a := 0, b := 0) {
    fs := (func << 4) | 0x0D                  ; 0x0D = numero de este programa, para reconocer su respuesta
    pedido := Buffer(20, 0)
    NumPut("UChar", 0x11, "UChar", dev, "UChar", idx, "UChar", fs, "UChar", a, "UChar", b, pedido)
    es := (r) => NumGet(r, 0, "UChar") = 0x11 && NumGet(r, 1, "UChar") = dev
        && ((NumGet(r, 2, "UChar") = idx && NumGet(r, 3, "UChar") = fs) || (NumGet(r, 2, "UChar") = 0xFF && NumGet(r, 3, "UChar") = idx && NumGet(r, 4, "UChar") = fs))
    r := HidPreguntar(ruta, pedido, 20, es, 150)
    return (r && NumGet(r, 2, "UChar") != 0xFF) ? r : ""
}

; shortcut: curva tipica de una pila de litio; cada modelo tiene la suya, sirve de aproximado
LogiVoltaje(mv) {
    static curva := [[4186, 100], [4067, 90], [3989, 80], [3922, 70], [3859, 60], [3811, 50], [3778, 40], [3751, 30], [3717, 20], [3671, 10], [3500, 0]]
    if (mv < 2000 || mv > 5000)
        return ""
    if (mv >= curva[1][1])
        return 100
    loop curva.Length - 1 {
        a := curva[A_Index], b := curva[A_Index + 1]
        if (mv >= b[1])
            return Round(b[2] + (mv - b[1]) * (a[2] - b[2]) / (a[1] - b[1]))
    }
    return 0
}

; ---------------- 3c. Razer: mouse con receptor HyperSpeed ----------------
; Reporte feature de 90 bytes (+1 del numero de reporte). Clase 0x07,
; comando 0x80 = bateria, 0-255. El "transaction id" cambia segun el modelo.
RazerBateria(cols) {
    pregunto := false
    for c in cols {
        if (c.featLen != 91)
            continue
        h := HidAbrir(c.ruta)
        if (h = -1)
            continue
        n := ""
        for tid in [0x1F, 0x3F, 0xFF] {
            p := Buffer(91, 0)
            NumPut("UChar", tid, p, 2)
            NumPut("UChar", 0x02, "UChar", 0x07, "UChar", 0x80, p, 6)   ; tamano, clase, comando
            crc := 0
            loop 86                           ; XOR de los bytes 2 a 87 del reporte
                crc ^= NumGet(p, A_Index + 2, "UChar")
            NumPut("UChar", crc, p, 89)
            if !DllCall("hid\HidD_SetFeature", "Ptr", h, "Ptr", p, "UInt", 91)
                break
            pregunto := true
            loop 5 {
                Sleep(20)
                r := Buffer(91, 0)
                if !DllCall("hid\HidD_GetFeature", "Ptr", h, "Ptr", r, "UInt", 91)
                    break
                estado := NumGet(r, 1, "UChar")
                if (estado = 0x01)            ; ocupado: todavia no contesta
                    continue
                if (estado = 0x02 && NumGet(r, 7, "UChar") = 0x07 && NumGet(r, 8, "UChar") = 0x80)
                    n := Round(NumGet(r, 10, "UChar") * 100 / 255)
                break
            }
            if (n != "")
                break
        }
        DllCall("CloseHandle", "Ptr", h)
        if (n != "")
            return {n: n, t: n "%"}
    }
    return pregunto ? 0 : ""
}
