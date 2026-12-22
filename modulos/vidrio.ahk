; =====================================================================
;  DeckLibre  ·  vidrio.ahk
;  El material del tema "Liquid Glass", hecho como se comporta el de Apple:
;   - Mira lo que hay DETRÁS de la tarjeta (y un poco más allá de su
;     borde), no el fondo de pantalla. Sin contenido detrás no hay vidrio:
;     se vería como un rectángulo de color.
;   - Lo desenfoca poco y lo refracta: cerca del borde lo de atrás se dobla
;     como en una lente, y se cuela lo que está justo afuera.
;   - Se adapta: sobre fondos claros se vuelve vidrio claro con texto oscuro;
;     sobre oscuros, vidrio oscuro con texto claro.
;   - Brillo especular en las esquinas y el borde un poco oscurecido.
;   - Nada de letras delgadas o muy chicas encima (ver Fuentes()).
;   - Con "Efectos de transparencia" apagado en Windows se esmerila (no
;     desaparece) y con contraste alto lleva fondo sólido y borde marcado.
;
;  Fluidez: el vidrio es una capa aparte del contenido de la tarjeta.
;   - Cada tarjeta guarda su contenido (texto, anillos...) y su "marco"
;     (escarcha y brillos) ya juntos; por cuadro solo se rehace la lente, a
;     media resolución, sin recortes (cada franja se pinta sobre la anterior).
;   - Lo que se repite en cada cuadro (achicar, la lente, agrandar) se hace
;     con GDI de Windows, que es unas 7 veces más rápido que GDI+ para eso.
;     Medido en una tarjeta de 300x180: cada cuadro cuesta unos 4-5 ms.
;   - La duplicación de escritorio de Windows (DXGI, la que usan las
;     grabadoras) dice qué partes de la pantalla cambiaron: si nada pasó
;     detrás de una tarjeta, no se hace nada. Si no está disponible, se
;     revisa con una captura normal 5 veces por segundo.
;   - Hasta 60 cuadros por segundo mientras algo se mueve detrás (20 cuando
;     todo está quieto); con los efectos de animación de Windows apagados,
;     como mucho 4.
;  Para poder mirar detrás, las tarjetas de vidrio se excluyen de las
;  capturas de pantalla (si no, se verían a sí mismas). Por eso con este
;  tema no salen en capturas ni en OBS.
; =====================================================================

; ---------------- Pintar una tarjeta (lo llama FondoTarjeta) ----------------
VidrioFondo(st, radioPx, t) {
    global gVidrioClaro
    Critical                                  ; los colores del texto dependen de esta tarjeta hasta que termine
    acc := VidrioAccesibilidad()
    real := st.HasOwnProp("gui") && st.gui is Gui && st.HasOwnProp("bits")
    if (!real || st.HasOwnProp("capturaVidrio") || acc.contraste || !VidrioExcluir(st, true)) {
        VidrioQuitar(st)                      ; vistas previas, contraste alto o Windows viejo
        VidrioPintarDirecto(st, radioPx, t, acc)
        return
    }
    v := VidrioPreparar(st, radioPx)
    if (!v.listo || v.x != st.x || v.y != st.y) {   ; primera vez o se movio: se captura ya
        if VidrioCapturarGDI(st, false)
            VidrioCuadro(st, true)
    }
    if (v.marcoClaro != v.claro || v.marcoAcc != acc.sinTransparencia)
        VidrioMarco(st, acc)
    st.vidrioClaro := v.claro, gVidrioClaro := v.claro, v.encimaSucio := true
    DllCall("gdiplus\GdipGraphicsClear", "Ptr", st.gfx, "UInt", 0)   ; la tarjeta lleva solo el contenido; el vidrio se pone al mostrarla
    VidrioCapas()[st.gui.Hwnd] := st
    VidrioMotor()
}

; Lo que se ve: lente + marco + contenido (lo llama MostrarCapa)
VidrioComponer(st) {
    v := st.vid, g := v.gSalida, hdc := v.salida.hdc
    if v.listo {
        DllCall("StretchBlt", "Ptr", hdc, "Int", 0, "Int", 0, "Int", v.W, "Int", v.H, "Ptr", v.lenteD.hdc, "Int", 0, "Int", 0, "Int", v.lw, "Int", v.lh, "UInt", 0x00CC0020)
        DllCall("BitBlt", "Ptr", hdc, "Int", 0, "Int", 0, "Int", v.W, "Int", v.H, "Ptr", v.alfa.hdc, "Int", 0, "Int", 0, "UInt", 0x00EE0086)   ; OR: opaco (GDI deja el alfa en 0)
        DllCall("gdiplus\GdipSetCompositingMode", "Ptr", g, "Int", 1)                 ; las esquinas, transparentes
        DllCall("gdiplus\GdipFillPath", "Ptr", g, "Ptr", v.transp, "Ptr", v.esquinas)
        DllCall("gdiplus\GdipSetCompositingMode", "Ptr", g, "Int", 0)
    } else
        DllCall("gdiplus\GdipGraphicsClear", "Ptr", g, "UInt", 0)
    if v.encimaSucio {                        ; el marco o el contenido cambiaron: se juntan otra vez
        DllCall("gdiplus\GdipGraphicsClear", "Ptr", v.gEncima, "UInt", 0)
        if v.marco
            DllCall("gdiplus\GdipDrawImageRectI", "Ptr", v.gEncima, "Ptr", v.marco, "Int", 0, "Int", 0, "Int", v.W, "Int", v.H)
        DllCall("gdiplus\GdipDrawImageRectI", "Ptr", v.gEncima, "Ptr", v.fg, "Int", 0, "Int", 0, "Int", v.W, "Int", v.H)
        v.encimaSucio := false
    }
    DllCall("gdiplus\GdipDrawImageRectI", "Ptr", g, "Ptr", v.encima, "Int", 0, "Int", 0, "Int", v.W, "Int", v.H)
    DllCall("gdiplus\GdipFlush", "Ptr", g, "Int", 1)
    return hdc
}

; Todo lo que se reutiliza cuadro a cuadro (se crea una vez por tamano)
VidrioPreparar(st, radioPx) {
    W := st.ancho, H := st.alto
    if st.HasOwnProp("vid") {
        v := st.vid
        if (v.W = W && v.H = H && v.radio = radioPx)
            return v
        VidrioLiberar(st)
    }
    k := st.HasOwnProp("k") ? st.k : 1
    v := {W: W, H: H, radio: radioPx, k: k, M: Round(12 * k), esc: 2, listo: false, x: "", y: "", claro: false
        , pend: "", pendDesde: 0, marco: 0, gMarco: 0, marcoClaro: "", marcoAcc: "", capD: 0, capBmp: 0
        , capDib: 0, tex: 0, texW: 0, texH: 0, texDev: 0, copia: 0, copiaTam: 0, encimaSucio: true}
    v.lw := Ceil(W / v.esc), v.lh := Ceil(H / v.esc)
    v.lenteD := NuevaDIB(v.lw, v.lh, true)            ; la lente, a media resolucion
    v.bandas := VidrioBandas(v)
    v.salida := NuevaDIB(W, H, true)                  ; lo que se ve
    g := 0
    DllCall("gdiplus\GdipCreateFromHDC", "Ptr", v.salida.hdc, "Ptr*", &g)
    DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", g, "Int", 4)
    v.gSalida := g
    v.alfa := NuevaDIB(W, H)                          ; solo alfa = 255 (para volver opaca la lente)
    a := 0, ga := 0
    DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", W, "Int", H, "Int", W * 4, "Int", 0x26200A, "Ptr", v.alfa.bits, "Ptr*", &a)
    DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", a, "Ptr*", &ga)
    DllCall("gdiplus\GdipGraphicsClear", "Ptr", ga, "UInt", 0xFF000000)
    DllCall("gdiplus\GdipDeleteGraphics", "Ptr", ga), DllCall("gdiplus\GdipDisposeImage", "Ptr", a)
    v.ruta := RutaRedondeada(0.5, 0.5, W - 1, H - 1, radioPx)
    esq := 0                                          ; lo que queda fuera de la forma redonda
    DllCall("gdiplus\GdipCreatePath", "Int", 0, "Ptr*", &esq)
    DllCall("gdiplus\GdipAddPathRectangle", "Ptr", esq, "Float", -1, "Float", -1, "Float", W + 2, "Float", H + 2)
    AgregarRedondeado(esq, 0.5, 0.5, W - 1, H - 1, radioPx)
    v.esquinas := esq, tr := 0
    DllCall("gdiplus\GdipCreateSolidFill", "UInt", 0, "Ptr*", &tr)
    v.transp := tr
    v.encima := NuevoBitmap(W, H), v.gEncima := GraficosDe(v.encima, 3)
    fg := 0                                           ; el contenido de la tarjeta, sin copiarlo
    DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", W, "Int", H, "Int", W * 4, "Int", 0xE200B, "Ptr", st.bits, "Ptr*", &fg)
    v.fg := fg
    st.vid := v
    return v
}

VidrioLiberar(st) {
    if !st.HasOwnProp("vid")
        return
    v := st.vid
    try VidrioCapas().Delete(st.gui.Hwnd)
    for g in [v.gSalida, v.gMarco, v.gEncima]
        if g
            DllCall("gdiplus\GdipDeleteGraphics", "Ptr", g)
    for b in [v.marco, v.fg, v.encima, v.capBmp]
        if b
            DllCall("gdiplus\GdipDisposeImage", "Ptr", b)
    DllCall("gdiplus\GdipDeletePath", "Ptr", v.ruta)
    DllCall("gdiplus\GdipDeletePath", "Ptr", v.esquinas)
    DllCall("gdiplus\GdipDeleteBrush", "Ptr", v.transp)
    for d in [v.salida, v.lenteD, v.alfa, v.capD, v.capDib]
        if d
            BorrarDIB(d)
    st.DeleteProp("vid")
}

; Deja de ser vidrio (otro tema): vuelve a salir en las capturas
VidrioQuitar(st) {
    VidrioLiberar(st)
    VidrioExcluir(st, false)
}

; ---------------- La lente ----------------
; Franjas junto al borde: en cada una lo de atras se ve un poco mas "estirado
; hacia afuera" (mas fuerte en la orilla), como el canto de una lente gruesa.
; Se pintan de afuera hacia adentro, cada una encima de la anterior: asi no
; hace falta recortar nada (recortar con rutas redondas era lo mas lento).
VidrioBandas(v) {
    n := 5, banda := Min(18 * v.k, Min(v.W, v.H) / 4), dmax := v.M * 0.9
    bandas := []
    loop n + 1 {
        i := A_Index - 1                      ; 0 = la orilla ... n = el centro
        bandas.Push({e: banda * i / n, d: (i < n) ? dmax * (1 - (i + 0.5) / n) ** 2 : 0})
    }
    return bandas
}

; Un cuadro: desenfoque, claro u oscuro, y la lente (todo a media resolucion)
VidrioCuadro(st, inmediato := false) {
    v := st.vid, c := v.capInfo
    Desenfocar(v.capBmp, 5 * v.k / v.esc)
    Saturar(v.capBmp, 35)                     ; mas color, como el vidrio de Apple
    lum := LuminanciaDIB(v.capD)
    deseado := v.claro ? lum > 0.50 : lum > 0.62      ; con margen, para que no parpadee
    if inmediato
        v.claro := deseado, v.pend := ""
    else if (deseado != v.claro) {
        if (v.pend != deseado)                ; se cambia solo si se sostiene un rato (lo hace VidrioTick)
            v.pend := deseado, v.pendDesde := A_TickCount
    } else
        v.pend := ""
    cx := v.M + v.W / 2, cy := v.M + v.H / 2, e := v.esc
    for b in v.bandas {
        ; destino: la tarjeta metida b.e; origen: lo mismo, agrandado b.d hacia afuera
        fx := (v.W + 2 * b.d) / v.W, fy := (v.H + 2 * b.d) / v.H
        sw := (v.W - 2 * b.e) * fx, sh := (v.H - 2 * b.e) * fy
        DllCall("StretchBlt", "Ptr", v.lenteD.hdc, "Int", Round(b.e / e), "Int", Round(b.e / e), "Int", Round((v.W - 2 * b.e) / e), "Int", Round((v.H - 2 * b.e) / e)
            , "Ptr", v.capD.hdc, "Int", Round((cx - sw / 2 - c.ox) / e), "Int", Round((cy - sh / 2 - c.oy) / e), "Int", Round(sw / e), "Int", Round(sh / e), "UInt", 0x00CC0020)
    }
    v.listo := true
}

; Escarcha que adapta el vidrio, brillo que baja desde arriba, borde
; oscurecido y brillo especular. Solo cambia si pasa de claro a oscuro.
VidrioMarco(st, acc) {
    v := st.vid, W := v.W, H := v.H, k := v.k, claro := v.claro
    if !v.marco
        v.marco := NuevoBitmap(W, H), v.gMarco := GraficosDe(v.marco, 3)
    g := v.gMarco, ruta := v.ruta
    DllCall("gdiplus\GdipGraphicsClear", "Ptr", g, "UInt", 0)
    if acc.sinTransparencia
        TemaRellenar(g, ruta, claro ? 0xE6F2F2F5 : 0xE61C1C21)
    else
        TemaRellenar(g, ruta, claro ? 0x4DFFFFFF : 0x29000000)
    TemaRellenarDegradado(g, ruta, 0, H * 0.5, claro ? 0x2EFFFFFF : 0x1AFFFFFF, 0x00FFFFFF)
    in1 := RutaRedondeada(1 * k, 1 * k, W - 2 * k, H - 2 * k, Max(1, v.radio - k))
    pe := 0
    DllCall("gdiplus\GdipCreatePen1", "UInt", claro ? 0x24000000 : 0x33000000, "Float", 1.6 * k, "Int", 2, "Ptr*", &pe)
    DllCall("gdiplus\GdipDrawPath", "Ptr", g, "Ptr", pe, "Ptr", in1)
    DllCall("gdiplus\GdipDeletePen", "Ptr", pe)
    VidrioBrillo(g, ruta, W, H, 1.3 * k, [0xF2FFFFFF, 0x47FFFFFF, 0x0AFFFFFF, 0x33FFFFFF, 0xB3FFFFFF])
    in2 := RutaRedondeada(2.2 * k, 2.2 * k, W - 4.4 * k, H - 4.4 * k, Max(1, v.radio - 2.2 * k))
    VidrioBrillo(g, in2, W, H, 1 * k, [0x66FFFFFF, 0x00FFFFFF, 0x00FFFFFF, 0x00FFFFFF, 0x38FFFFFF])
    DllCall("gdiplus\GdipDeletePath", "Ptr", in1)
    DllCall("gdiplus\GdipDeletePath", "Ptr", in2)
    v.marcoClaro := claro, v.marcoAcc := acc.sinTransparencia, v.encimaSucio := true
}

; ---------------- Lo que hay detras ----------------
; Captura normal de Windows (lenta, unos 10 ms): para la primera vez, cuando
; la tarjeta se mueve, y si no hay duplicacion de escritorio.
; Devuelve "cambio", "igual" (nada cambio detras) o false.
VidrioCapturarGDI(st, comparar := true) {
    v := st.vid, M := v.M
    x := st.x - M, y := st.y - M, w := v.W + 2 * M, h := v.H + 2 * M
    viejo := DllCall("SetThreadDpiAwarenessContext", "Ptr", -4, "Ptr")
    try {
        vx := DllCall("GetSystemMetrics", "Int", 76), vy := DllCall("GetSystemMetrics", "Int", 77)
        cx := Max(x, vx), cy := Max(y, vy)
        cr := Min(x + w, vx + DllCall("GetSystemMetrics", "Int", 78)), cb := Min(y + h, vy + DllCall("GetSystemMetrics", "Int", 79))
        if (cr - cx < 4 || cb - cy < 4)
            return false
        cw := cr - cx, ch := cb - cy
        if (!v.capDib || v.capDib.w != cw || v.capDib.h != ch) {
            if v.capDib
                BorrarDIB(v.capDib)
            v.capDib := NuevaDIB(cw, ch)
        }
        sdc := DllCall("GetDC", "Ptr", 0, "Ptr")
        DllCall("BitBlt", "Ptr", v.capDib.hdc, "Int", 0, "Int", 0, "Int", cw, "Int", ch, "Ptr", sdc, "Int", cx, "Int", cy, "UInt", 0x00CC0020 | 0x40000000)
        DllCall("ReleaseDC", "Ptr", 0, "Ptr", sdc)
    } finally {
        if viejo
            DllCall("SetThreadDpiAwarenessContext", "Ptr", viejo, "Ptr")
    }
    if (comparar && VidrioIgual(v, v.capDib.bits, cw * ch * 4, st))
        return "igual"
    VidrioCargarCaptura(v, v.capDib.bits, cw * 4, cw, ch, cx - x, cy - y)
    v.x := st.x, v.y := st.y
    return "cambio"
}

; true si lo capturado es igual a lo de la vez pasada (y la tarjeta no se movio)
VidrioIgual(v, p, tam, st) {
    if (v.listo && v.copia && v.copiaTam = tam && v.x = st.x && v.y = st.y
        && DllCall("ntdll\RtlCompareMemory", "Ptr", p, "Ptr", v.copia, "UPtr", tam, "UPtr") = tam)
        return true
    if (!v.copia || v.copiaTam != tam)
        v.copia := Buffer(tam), v.copiaTam := tam
    DllCall("ntdll\RtlMoveMemory", "Ptr", v.copia, "Ptr", p, "UPtr", tam)
    return false
}

; Pasa los pixeles capturados al bitmap de media resolucion de la tarjeta
VidrioCargarCaptura(v, p, pitch, cw, ch, ox, oy) {
    hw := Ceil(cw / v.esc), hh := Ceil(ch / v.esc)
    if (!v.capD || v.capD.w != hw || v.capD.h != hh) {
        if v.capBmp
            DllCall("gdiplus\GdipDisposeImage", "Ptr", v.capBmp)
        if v.capD
            BorrarDIB(v.capD)
        v.capD := NuevaDIB(hw, hh, true), b := 0
        DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", hw, "Int", hh, "Int", hw * 4, "Int", 0x22009, "Ptr", v.capD.bits, "Ptr*", &b)
        v.capBmp := b                         ; la misma memoria, para desenfocarla con GDI+
        v.capBi := Buffer(40, 0)
    }
    bi := v.capBi                             ; la imagen capturada (de arriba hacia abajo)
    NumPut("UInt", 40, bi, 0), NumPut("Int", pitch // 4, bi, 4), NumPut("Int", -ch, bi, 8), NumPut("UShort", 1, bi, 12), NumPut("UShort", 32, bi, 14)
    DllCall("StretchDIBits", "Ptr", v.capD.hdc, "Int", 0, "Int", 0, "Int", hw, "Int", hh, "Int", 0, "Int", 0, "Int", cw, "Int", ch
        , "Ptr", p, "Ptr", bi, "UInt", 0, "UInt", 0x00CC0020)
    v.capInfo := {ox: ox, oy: oy}
}

; ---------------- El motor: sigue lo que pasa detras ----------------
VidrioCapas() {
    static capas := Map()
    return capas
}

; parar: apaga el motor. cambio: algo se movio detras (va a 60 por segundo)
VidrioMotor(parar := false, cambio := false) {
    static intervalo := 0, ultimoCambio := 0
    if parar {
        SetTimer(VidrioTick, 0), intervalo := 0
        return
    }
    if cambio
        ultimoCambio := A_TickCount
    if VidrioMovimientoReducido()
        quiero := 250                         ; con menos animaciones: 4 por segundo
    else
        quiero := (A_TickCount - ultimoCambio < 2000) ? 16 : 50
    if (intervalo != quiero)
        SetTimer(VidrioTick, quiero), intervalo := quiero
}

VidrioTick() {
    capas := VidrioCapas()
    for hwnd, st in capas.Clone()             ; tarjetas que ya no existen
        if !DllCall("IsWindow", "Ptr", hwnd)
            capas.Delete(hwnd)
    if (!capas.Count || !TemaW().HasOwnProp("vidrio")) {
        VidrioMotor(true)
        return
    }
    dda := VidrioDDA()
    hubo := dda.ok ? VidrioTickDDA(capas) : VidrioTickGDI(capas)
    VidrioMotor(false, hubo)
    ; pasar de claro a oscuro (o al reves) solo si se sostuvo un momento
    for hwnd, st in capas.Clone() {
        v := st.HasOwnProp("vid") ? st.vid : 0
        if (v && v.pend != "" && A_TickCount - v.pendDesde > 300) {
            v.claro := v.pend, v.pend := ""
            VidrioRedibujarCapa(st)           ; el texto cambia de color
        }
    }
}

; Sin duplicacion de escritorio: una captura normal 5 veces por segundo
VidrioTickGDI(capas) {
    static ultima := 0
    if (A_TickCount - ultima < 200)           ; la captura normal es lenta: 5 veces por segundo
        return false
    ultima := A_TickCount, hubo := false
    for hwnd, st in capas.Clone()
        if (st.HasOwnProp("vid") && VidrioCapturarGDI(st) = "cambio") {
            VidrioCuadro(st)
            MostrarCapa(st)
            hubo := true
        }
    return hubo
}

VidrioTickDDA(capas) {
    hubo := false
    for s in VidrioDDA().salidas {
        tiene := false                        ; las pantallas sin tarjetas de vidrio ni se revisan
        for hwnd, st in capas
            if VidrioEnSalida(st, s) {
                tiene := true
                break
            }
        if !tiene
            continue
        info := Buffer(48, 0), res := 0
        hr := ComCall(8, s.dup, "UInt", 0, "Ptr", info, "Ptr*", &res, "Int")      ; AcquireNextFrame (sin esperar)
        if ((hr & 0xFFFFFFFF) = 0x887A0027)  ; no hubo cuadro nuevo: nada que hacer
            continue
        if (hr < 0) {                         ; se perdio el acceso (cambio de resolucion, pantalla segura...)
            VidrioDDA("reiniciar")
            return hubo
        }
        res := ComValue(13, res)
        try {
            if NumGet(info, 16, "UInt") {     ; AccumulatedFrames: cambio la imagen (no solo el mouse)
                sucios := VidrioRectsSucios(s.dup, info)
                tex := ComObjQuery(res, "{6F15AAF2-D208-4E89-9AB4-489535D34F9C}")      ; ID3D11Texture2D
                for hwnd, st in capas.Clone() {
                    if !(st.HasOwnProp("vid") && VidrioEnSalida(st, s) && VidrioToca(st, s, sucios))
                        continue
                    if (VidrioCopiarDDA(st, s, tex) = "cambio") {
                        VidrioCuadro(st)
                        MostrarCapa(st)
                        hubo := true
                    }
                }
            }
        } finally
            ComCall(14, s.dup, "Int")         ; ReleaseFrame
    }
    return hubo
}

VidrioEnSalida(st, s) {
    x := st.x + st.ancho // 2, y := st.y + st.alto // 2
    return x >= s.l && x < s.r && y >= s.t && y < s.b
}

; Rectangulos que cambiaron en este cuadro (0 = no se sabe: revisar todo)
VidrioRectsSucios(dup, info) {
    tam := NumGet(info, 40, "UInt")
    if !tam
        return []
    rects := [], buf := Buffer(tam, 0), req := 0
    if (ComCall(10, dup, "UInt", tam, "Ptr", buf, "UInt*", &req, "Int") < 0)       ; GetFrameMoveRects
        return 0
    loop req // 24
        o := (A_Index - 1) * 24 + 8, rects.Push([NumGet(buf, o, "Int"), NumGet(buf, o + 4, "Int"), NumGet(buf, o + 8, "Int"), NumGet(buf, o + 12, "Int")])
    if (ComCall(9, dup, "UInt", tam, "Ptr", buf, "UInt*", &req, "Int") < 0)        ; GetFrameDirtyRects
        return 0
    loop req // 16
        o := (A_Index - 1) * 16, rects.Push([NumGet(buf, o, "Int"), NumGet(buf, o + 4, "Int"), NumGet(buf, o + 8, "Int"), NumGet(buf, o + 12, "Int")])
    return rects
}

; Si algo cambio dentro de lo que mira la tarjeta
VidrioToca(st, s, rects) {
    if !IsObject(rects) || !st.vid.listo
        return true
    M := st.vid.M, l := st.x - M - s.l, t := st.y - M - s.t, r := l + st.ancho + 2 * M, b := t + st.alto + 2 * M
    for q in rects
        if (q[1] < r && l < q[3] && q[2] < b && t < q[4])
            return true
    return false
}

; Copia de la GPU solo el pedazo que mira la tarjeta
VidrioCopiarDDA(st, s, tex) {
    v := st.vid, M := v.M
    x := st.x - M, y := st.y - M
    cx := Max(x, s.l), cy := Max(y, s.t), cr := Min(x + v.W + 2 * M, s.r), cb := Min(y + v.H + 2 * M, s.b)
    if (cr - cx < 4 || cb - cy < 4)
        return false
    cw := cr - cx, ch := cb - cy
    if (!v.tex || v.texW != cw || v.texH != ch || v.texDev != s.dev.Ptr) {       ; textura de lectura de ese tamano
        desc := Buffer(44, 0)
        for i, val in [cw, ch, 1, 1, 87, 1, 0, 3, 0, 0x20000, 0]                   ; BGRA, uso STAGING, lectura por CPU
            NumPut("UInt", val, desc, (i - 1) * 4)
        t := 0
        if (ComCall(5, s.dev, "Ptr", desc, "Ptr", 0, "Ptr*", &t, "Int") < 0)        ; CreateTexture2D
            return false
        v.tex := ComValue(13, t), v.texW := cw, v.texH := ch, v.texDev := s.dev.Ptr
    }
    caja := Buffer(24, 0)
    for i, val in [cx - s.l, cy - s.t, 0, cr - s.l, cb - s.t, 1]
        NumPut("UInt", val, caja, (i - 1) * 4)
    ComCall(46, s.ctx, "Ptr", v.tex, "UInt", 0, "UInt", 0, "UInt", 0, "UInt", 0, "Ptr", tex, "UInt", 0, "Ptr", caja, "Int")   ; CopySubresourceRegion
    mapa := Buffer(16, 0)
    if (ComCall(14, s.ctx, "Ptr", v.tex, "UInt", 0, "Int", 1, "UInt", 0, "Ptr", mapa, "Int") < 0)       ; Map (lectura)
        return false
    p := NumGet(mapa, 0, "Ptr"), pitch := NumGet(mapa, A_PtrSize, "UInt")
    resultado := "igual"
    if !VidrioIgual(v, p, pitch * ch, st) {
        VidrioCargarCaptura(v, p, pitch, cw, ch, cx - x, cy - y)
        v.x := st.x, v.y := st.y
        resultado := "cambio"
    }
    ComCall(15, s.ctx, "Ptr", v.tex, "UInt", 0, "Int")                               ; Unmap
    return resultado
}

; Duplicacion de escritorio (DXGI): una por cada pantalla conectada
VidrioDDA(accion := "") {
    static estado := 0, falloEn := 0
    if (accion = "reiniciar") {
        estado := 0, falloEn := 0
        return
    }
    if estado
        return estado
    if (falloEn && A_TickCount - falloEn < 15000)     ; si fallo, se usa la captura normal un rato
        return {ok: false}
    viejo := DllCall("SetThreadDpiAwarenessContext", "Ptr", -4, "Ptr")   ; lo pide DuplicateOutput
    try estado := VidrioCrearDDA()
    catch
        estado := 0
    if viejo
        DllCall("SetThreadDpiAwarenessContext", "Ptr", viejo, "Ptr")
    if (!estado || !estado.salidas.Length) {
        estado := 0, falloEn := A_TickCount
        return {ok: false}
    }
    return estado
}

VidrioCrearDDA() {
    static d3d := DllCall("LoadLibrary", "Str", "d3d11", "Ptr"), dxgi := DllCall("LoadLibrary", "Str", "dxgi", "Ptr")
    fab := 0
    if (DllCall("dxgi\CreateDXGIFactory1", "Ptr", GuidBuf("{770AAE78-F26F-4DBA-A829-253C83D1B387}"), "Ptr*", &fab, "Int") < 0)
        return 0
    fab := ComValue(13, fab)
    salidas := [], i := 0
    loop {
        ad := 0
        if (ComCall(12, fab, "UInt", i++, "Ptr*", &ad, "Int") < 0)                   ; EnumAdapters1
            break
        ad := ComValue(13, ad), dev := 0, ctx := 0, j := 0
        loop {
            sal := 0
            if (ComCall(7, ad, "UInt", j++, "Ptr*", &sal, "Int") < 0)                ; EnumOutputs
                break
            sal := ComValue(13, sal)
            desc := Buffer(96, 0)
            ComCall(7, sal, "Ptr", desc)                                             ; GetDesc
            if (!NumGet(desc, 80, "Int") || NumGet(desc, 84, "Int") > 1)             ; no conectada, o girada
                continue
            if !dev {
                d := 0, c := 0, nivel := 0
                if (DllCall("d3d11\D3D11CreateDevice", "Ptr", ad, "Int", 0, "Ptr", 0, "UInt", 0x20, "Ptr", 0, "UInt", 0, "UInt", 7
                    , "Ptr*", &d, "Int*", &nivel, "Ptr*", &c, "Int") < 0)
                    break
                dev := ComValue(13, d), ctx := ComValue(13, c)
            }
            sal1 := ComObjQuery(sal, "{00CDDEA8-939B-4B83-A340-A685226666CC}")       ; IDXGIOutput1
            dup := 0
            if (ComCall(22, sal1, "Ptr", dev, "Ptr*", &dup, "Int") < 0)              ; DuplicateOutput
                continue
            salidas.Push({dup: ComValue(13, dup), dev: dev, ctx: ctx
                , l: NumGet(desc, 64, "Int"), t: NumGet(desc, 68, "Int"), r: NumGet(desc, 72, "Int"), b: NumGet(desc, 76, "Int")})
        }
    }
    return {ok: true, salidas: salidas}
}

; Cuando el vidrio pasa de claro a oscuro, la tarjeta se repinta con sus colores
VidrioRedibujarCapa(st) {
    for id, w in gWidgets {
        if (w.st = st) {
            try {
                switch id {
                    case "reloj":      TickReloj()
                    case "calendario": w.dia := "", TickCalendario()
                    case "clima":      ClimaDibujar(w)
                    case "buds":       BtRedibujar()
                    default:           MostrarCapa(st)
                }
            }
            return
        }
    }
    if (gRec && gRec = st && gRec.HasOwnProp("ultimo")) {
        try DibujarRecursos(gRec.ultimo)
    } else if (gTimer && gTimer.capa = st) {
        try DibujarTimer()
    } else
        MostrarCapa(st)
}

; ---------------- Pintado directo (vistas previas, contraste alto, Windows viejo) ----------------
VidrioPintarDirecto(st, radioPx, t, acc) {
    global gVidrioClaro
    gfx := st.gfx, k := st.HasOwnProp("k") ? st.k : 1, W := st.ancho, H := st.alto
    DllCall("gdiplus\GdipGraphicsClear", "Ptr", gfx, "UInt", 0)
    ruta := RutaRedondeada(0.5, 0.5, W - 1, H - 1, radioPx)
    if acc.contraste {                        ; contraste alto: fondo solido y borde marcado
        gVidrioClaro := false
        TemaRellenar(gfx, ruta, 0xFF000000)
        pe := 0
        DllCall("gdiplus\GdipCreatePen1", "UInt", 0xFFFFFFFF, "Float", 2 * k, "Int", 2, "Ptr*", &pe)
        DllCall("gdiplus\GdipDrawPath", "Ptr", gfx, "Ptr", pe, "Ptr", ruta)
        DllCall("gdiplus\GdipDeletePen", "Ptr", pe)
        DllCall("gdiplus\GdipDeletePath", "Ptr", ruta)
        return
    }
    M := Round(12 * k)
    cap := st.HasOwnProp("capturaVidrio") ? st.capturaVidrio : (st.HasOwnProp("x") ? VidrioDesdeFondo(st, M) : 0)
    claro := false
    if cap {
        if st.HasOwnProp("capturaVidrio")     ; el fondo de pantalla ya viene desenfocado
            Desenfocar(cap.bmp, t.desenfoque * k / cap.esc)
        claro := Luminancia(cap.bmp) > 0.62
        img := VidrioLente(cap, W, H, M, radioPx, k)
        br := 0
        DllCall("gdiplus\GdipCreateTexture", "Ptr", img, "Int", 0, "Ptr*", &br)
        DllCall("gdiplus\GdipFillPath", "Ptr", gfx, "Ptr", br, "Ptr", ruta)
        DllCall("gdiplus\GdipDeleteBrush", "Ptr", br)
        DllCall("gdiplus\GdipDisposeImage", "Ptr", img)
    }
    st.vidrioClaro := claro, gVidrioClaro := claro
    if acc.sinTransparencia
        TemaRellenar(gfx, ruta, claro ? 0xE6F2F2F5 : 0xE61C1C21)
    else
        TemaRellenar(gfx, ruta, claro ? 0x4DFFFFFF : 0x29000000)
    TemaRellenarDegradado(gfx, ruta, 0, H * 0.5, claro ? 0x2EFFFFFF : 0x1AFFFFFF, 0x00FFFFFF)
    in1 := RutaRedondeada(1 * k, 1 * k, W - 2 * k, H - 2 * k, Max(1, radioPx - k))
    pe := 0
    DllCall("gdiplus\GdipCreatePen1", "UInt", claro ? 0x24000000 : 0x33000000, "Float", 1.6 * k, "Int", 2, "Ptr*", &pe)
    DllCall("gdiplus\GdipDrawPath", "Ptr", gfx, "Ptr", pe, "Ptr", in1)
    DllCall("gdiplus\GdipDeletePen", "Ptr", pe)
    VidrioBrillo(gfx, ruta, W, H, 1.3 * k, [0xF2FFFFFF, 0x47FFFFFF, 0x0AFFFFFF, 0x33FFFFFF, 0xB3FFFFFF])
    in2 := RutaRedondeada(2.2 * k, 2.2 * k, W - 4.4 * k, H - 4.4 * k, Max(1, radioPx - 2.2 * k))
    VidrioBrillo(gfx, in2, W, H, 1 * k, [0x66FFFFFF, 0x00FFFFFF, 0x00FFFFFF, 0x00FFFFFF, 0x38FFFFFF])
    for r in [ruta, in1, in2]
        DllCall("gdiplus\GdipDeletePath", "Ptr", r)
}

; Lente a resolucion completa (solo para el pintado directo)
VidrioLente(cap, W, H, M, radioPx, k) {
    img := NuevoBitmap(W, H), g := GraficosDe(img, 6), ia := VidrioAtributos()
    n := 7, banda := Min(18 * k, Min(W, H) / 4), dmax := M * 0.9
    cx := M + W / 2, cy := M + H / 2
    loop n + 1 {
        i := A_Index - 1
        e1 := banda * i / n, e2 := banda * (i + 1) / n
        d := (i < n) ? dmax * (1 - (i + 0.5) / n) ** 2 : 0
        cl := 0
        DllCall("gdiplus\GdipCreatePath", "Int", 0, "Ptr*", &cl)
        AgregarRedondeado(cl, e1, e1, W - 2 * e1, H - 2 * e1, Max(0.5, radioPx - e1))
        if (i < n)
            AgregarRedondeado(cl, e2, e2, W - 2 * e2, H - 2 * e2, Max(0.5, radioPx - e2))
        DllCall("gdiplus\GdipSetClipPath", "Ptr", g, "Ptr", cl, "Int", 0)
        sw := W + 2 * d, sh := H + 2 * d
        DllCall("gdiplus\GdipDrawImageRectRect", "Ptr", g, "Ptr", cap.bmp, "Float", 0, "Float", 0, "Float", W, "Float", H
            , "Float", (cx - sw / 2 - cap.ox) / cap.esc, "Float", (cy - sh / 2 - cap.oy) / cap.esc, "Float", sw / cap.esc, "Float", sh / cap.esc
            , "Int", 2, "Ptr", ia, "Ptr", 0, "Ptr", 0)
        DllCall("gdiplus\GdipResetClip", "Ptr", g)
        DllCall("gdiplus\GdipDeletePath", "Ptr", cl)
    }
    DllCall("gdiplus\GdipDisposeImageAttributes", "Ptr", ia)
    DllCall("gdiplus\GdipDeleteGraphics", "Ptr", g)
    return img
}

; Si Windows no deja excluir la tarjeta de las capturas: el fondo de pantalla
VidrioDesdeFondo(st, M) {
    viejo := DllCall("SetThreadDpiAwarenessContext", "Ptr", -4, "Ptr")
    try {
        f := TemaFondoMonitor(MonitorDePunto(st.x + st.ancho // 2, st.y + st.alto // 2), 14)
    } finally {
        if viejo
            DllCall("SetThreadDpiAwarenessContext", "Ptr", viejo, "Ptr")
    }
    return f ? {bmp: f.bmp, ox: f.l - (st.x - M), oy: f.t - (st.y - M), esc: f.esc} : 0
}

; Pedazo de una imagen (para las vistas previas de la ventana Diseño)
VidrioRecorte(src, x, y, w, h) {
    bmp := NuevoBitmap(w, h), g := GraficosDe(bmp, 2)
    DllCall("gdiplus\GdipDrawImageRectRectI", "Ptr", g, "Ptr", src, "Int", 0, "Int", 0, "Int", w, "Int", h, "Int", x, "Int", y, "Int", w, "Int", h, "Int", 2, "Ptr", 0, "Ptr", 0, "Ptr", 0)
    DllCall("gdiplus\GdipDeleteGraphics", "Ptr", g)
    return {bmp: bmp, ox: 0, oy: 0, esc: 1}
}

; ---------------- Ayudas ----------------
NuevoBitmap(w, h) {
    b := 0
    DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", w, "Int", h, "Int", 0, "Int", 0x26200A, "Ptr", 0, "Ptr*", &b)
    return b
}

GraficosDe(bmp, interpolacion) {
    g := 0
    DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", bmp, "Ptr*", &g)
    DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", g, "Int", 4)
    DllCall("gdiplus\GdipSetInterpolationMode", "Ptr", g, "Int", interpolacion)
    DllCall("gdiplus\GdipSetPixelOffsetMode", "Ptr", g, "Int", 4)
    return g
}

; DIB de 32 bits con su DC (para capturar y para mostrar con UpdateLayeredWindow)
NuevaDIB(w, h, suave := false) {
    bi := Buffer(40, 0)
    NumPut("UInt", 40, bi, 0), NumPut("Int", w, bi, 4), NumPut("Int", -h, bi, 8), NumPut("UShort", 1, bi, 12), NumPut("UShort", 32, bi, 14)
    hdc := DllCall("CreateCompatibleDC", "Ptr", 0, "Ptr"), bits := 0
    hbm := DllCall("CreateDIBSection", "Ptr", hdc, "Ptr", bi, "UInt", 0, "Ptr*", &bits, "Ptr", 0, "UInt", 0, "Ptr")
    if suave {                                ; al agrandar o achicar, promedia (HALFTONE)
        DllCall("SetStretchBltMode", "Ptr", hdc, "Int", 4)
        DllCall("SetBrushOrgEx", "Ptr", hdc, "Int", 0, "Int", 0, "Ptr", 0)
    }
    return {hdc: hdc, hbm: hbm, obm: DllCall("SelectObject", "Ptr", hdc, "Ptr", hbm, "Ptr"), bits: bits, w: w, h: h}
}

BorrarDIB(d) {
    DllCall("SelectObject", "Ptr", d.hdc, "Ptr", d.obm)
    DllCall("DeleteObject", "Ptr", d.hbm)
    DllCall("DeleteDC", "Ptr", d.hdc)
}

; Sin bordes raros en las orillas; conColor: mas color en lo de atras (el
; vidrio de Apple lo hace mas vivo)
VidrioAtributos(conColor := true) {
    ia := 0
    DllCall("gdiplus\GdipCreateImageAttributes", "Ptr*", &ia)
    DllCall("gdiplus\GdipSetImageAttributesWrapMode", "Ptr", ia, "Int", 4, "UInt", 0, "Int", 0)
    if conColor
        DllCall("gdiplus\GdipSetImageAttributesColorMatrix", "Ptr", ia, "Int", 0, "Int", 1, "Ptr", MatrizColor(1.35, 0), "Ptr", 0, "Int", 0)
    return ia
}

AgregarRedondeado(ruta, x, y, w, h, radio) {
    dd := radio * 2
    DllCall("gdiplus\GdipAddPathArc", "Ptr", ruta, "Float", x, "Float", y, "Float", dd, "Float", dd, "Float", 180, "Float", 90)
    DllCall("gdiplus\GdipAddPathArc", "Ptr", ruta, "Float", x + w - dd, "Float", y, "Float", dd, "Float", dd, "Float", 270, "Float", 90)
    DllCall("gdiplus\GdipAddPathArc", "Ptr", ruta, "Float", x + w - dd, "Float", y + h - dd, "Float", dd, "Float", dd, "Float", 0, "Float", 90)
    DllCall("gdiplus\GdipAddPathArc", "Ptr", ruta, "Float", x, "Float", y + h - dd, "Float", dd, "Float", dd, "Float", 90, "Float", 90)
    DllCall("gdiplus\GdipClosePathFigure", "Ptr", ruta)
}

; Borde con un degradado en diagonal (de arriba a la izquierda a abajo a la derecha)
VidrioBrillo(gfx, ruta, W, H, grosor, colores) {
    lb := TemaDegradado(-1, -1, W + 1, H + 1, colores[1], colores[colores.Length])
    cols := Buffer(4 * colores.Length), pos := Buffer(4 * colores.Length)
    for i, c in colores
        NumPut("UInt", c, cols, (i - 1) * 4), NumPut("Float", (i - 1) / (colores.Length - 1), pos, (i - 1) * 4)
    DllCall("gdiplus\GdipSetLinePresetBlend", "Ptr", lb, "Ptr", cols, "Ptr", pos, "Int", colores.Length)
    pe := 0
    DllCall("gdiplus\GdipCreatePen2", "Ptr", lb, "Float", grosor, "Int", 2, "Ptr*", &pe)
    DllCall("gdiplus\GdipDrawPath", "Ptr", gfx, "Ptr", pe, "Ptr", ruta)
    DllCall("gdiplus\GdipDeletePen", "Ptr", pe)
    DllCall("gdiplus\GdipDeleteBrush", "Ptr", lb)
}

; Brillo promedio de una DIB, leyendo 64 pixeles directo de la memoria
LuminanciaDIB(d) {
    suma := 0
    loop 8 {
        fila := d.bits + Floor((A_Index - 0.5) * d.h / 8) * d.w * 4
        loop 8 {
            c := NumGet(fila, Floor((A_Index - 0.5) * d.w / 8) * 4, "UInt")
            suma += 0.2126 * ((c >> 16) & 0xFF) + 0.7152 * ((c >> 8) & 0xFF) + 0.0722 * (c & 0xFF)
        }
    }
    return suma / (64 * 255)
}

; Mas o menos saturacion (-100 a 100) con el efecto de GDI+
Saturar(bmp, nivel) {
    static guid := 0
    if !guid {
        guid := Buffer(16)
        DllCall("ole32\CLSIDFromString", "Str", "{8B2DD6C3-EB07-4D87-A5F0-7108E26A9C5F}", "Ptr", guid)   ; HueSaturationLightness
    }
    par := Buffer(12, 0)
    NumPut("Int", nivel, par, 4)
    return EfectoGDIP(bmp, guid, par)
}

EfectoGDIP(bmp, guid, par) {
    ef := 0
    try {
        if (A_PtrSize = 8)
            DllCall("gdiplus\GdipCreateEffect", "Ptr", guid, "Ptr*", &ef)
        else
            DllCall("gdiplus\GdipCreateEffect", "UInt", NumGet(guid, 0, "UInt"), "UInt", NumGet(guid, 4, "UInt"), "UInt", NumGet(guid, 8, "UInt"), "UInt", NumGet(guid, 12, "UInt"), "Ptr*", &ef)
    }
    if !ef
        return false
    DllCall("gdiplus\GdipSetEffectParameters", "Ptr", ef, "Ptr", par, "UInt", par.Size)
    r := DllCall("gdiplus\GdipBitmapApplyEffect", "Ptr", bmp, "Ptr", ef, "Ptr", 0, "Int", 0, "Ptr", 0, "Ptr", 0)
    DllCall("gdiplus\GdipDeleteEffect", "Ptr", ef)
    return r = 0
}

; Brillo promedio de 0 (negro) a 1 (blanco)
Luminancia(bmp) {
    static peq := 0, g := 0
    if !peq
        peq := NuevoBitmap(8, 8), g := GraficosDe(peq, 7)
    w := 0, h := 0, suma := 0
    DllCall("gdiplus\GdipGetImageWidth", "Ptr", bmp, "UInt*", &w)
    DllCall("gdiplus\GdipGetImageHeight", "Ptr", bmp, "UInt*", &h)
    DllCall("gdiplus\GdipDrawImageRectRectI", "Ptr", g, "Ptr", bmp, "Int", 0, "Int", 0, "Int", 8, "Int", 8, "Int", 0, "Int", 0, "Int", w, "Int", h, "Int", 2, "Ptr", 0, "Ptr", 0, "Ptr", 0)
    loop 64 {
        c := 0
        DllCall("gdiplus\GdipBitmapGetPixel", "Ptr", peq, "Int", Mod(A_Index - 1, 8), "Int", (A_Index - 1) // 8, "UInt*", &c)
        suma += (0.2126 * ((c >> 16) & 0xFF) + 0.7152 * ((c >> 8) & 0xFF) + 0.0722 * (c & 0xFF)) / 255
    }
    return suma / 64
}

; La tarjeta de vidrio no debe salir en las capturas (ni en la suya propia)
VidrioExcluir(st, si) {
    if !(st.HasOwnProp("gui") && st.gui is Gui)
        return true
    if ((st.HasOwnProp("excluida") ? st.excluida : false) = si)
        return true
    ok := DllCall("SetWindowDisplayAffinity", "Ptr", st.gui.Hwnd, "UInt", si ? 0x11 : 0)   ; 0x11 = WDA_EXCLUDEFROMCAPTURE
    if ok
        st.excluida := si
    return ok || !si
}

; Ajustes de Windows: "Efectos de transparencia" y "Contraste alto"
VidrioAccesibilidad() {
    static ultimo := 0, cuando := 0
    if (ultimo && A_TickCount - cuando < 5000)
        return ultimo
    trans := 1
    try trans := RegRead("HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize", "EnableTransparency", 1)
    hc := Buffer(A_PtrSize = 8 ? 16 : 12, 0)                  ; HIGHCONTRAST
    NumPut("UInt", hc.Size, hc, 0)
    DllCall("SystemParametersInfo", "UInt", 0x42, "UInt", hc.Size, "Ptr", hc, "UInt", 0)
    ultimo := {sinTransparencia: trans = 0, contraste: (NumGet(hc, 4, "UInt") & 1) != 0}, cuando := A_TickCount
    return ultimo
}

; "Efectos de animación" apagados en Windows = menos movimiento
VidrioMovimientoReducido() {
    static valor := false, cuando := 0
    if (cuando && A_TickCount - cuando < 5000)
        return valor
    anim := 1
    DllCall("SystemParametersInfo", "UInt", 0x1042, "UInt", 0, "Int*", &anim, "UInt", 0)   ; SPI_GETCLIENTAREAANIMATION
    valor := !anim, cuando := A_TickCount
    return valor
}
