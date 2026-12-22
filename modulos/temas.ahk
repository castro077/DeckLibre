; =====================================================================
;  DeckLibre  ·  temas.ahk
;  Diseños de las tarjetas en pantalla (widgets, monitor de recursos,
;  temporizador, hoja de teclas): Oscuro, Liquid Glass, Mica, Claro,
;  Neón, AMOLED y Material You. Se eligen en el configurador, botón
;  "Diseño".
;
;  Cada tema define el fondo de la tarjeta y una tabla que cambia los
;  colores "de siempre" (texto blanco, grises, azul...) por los suyos:
;  así los widgets no tienen que saber qué tema está puesto.
;
;  Liquid Glass y Mica toman el fondo de pantalla que queda detrás de la
;  tarjeta y lo desenfocan (como Mica de Windows 11). El desenfoque de
;  Windows (SetWindowCompositionAttribute) no sirve aquí: en ventanas con
;  transparencia por pixel pinta el rectángulo completo, con esquinas negras.
; =====================================================================

TemasLista() {
    static lista := 0
    if lista
        return lista
    lista := [
        ; Tecla: cada tarjeta es una tecla grande de carbon mate con su canto oscuro abajo,
        ; letra Bahnschrift color hueso; el unico color es el de lo que muestra
        {id: "tecla", n: "Tecla", d: "Carbón mate con su canto abajo, como una tecla de verdad.", radio: 0.7
            , tecla: true, fondo: 0xFF2A2B30, borde: 0
            , colores: Map(0xFFF4F4F5, 0xFFECE9E2, 0xFFE4E4E7, 0xFFE2DED6, 0xFFD4D4D8, 0xFFCFCAC0, 0xFFA1A1AA, 0xFFA7A39B
                , 0xFF8B8B93, 0xFF8D8A84, 0xFF71717A, 0xFF76736D, 0xFF5B5B63, 0xFF5F5C57
                , 0x14FFFFFF, 0x14FFF6E8, 0x1FFFFFFF, 0x22FFF6E8, 0x24FFFFFF, 0x26FFF6E8, 0xFF131316, 0xFF2A2B30)},
        {id: "oscuro", n: "Oscuro", d: "El de siempre: gris carbón, discreto.", radio: 1
            , fondo: 0xF2131316, borde: 0x24FFFFFF, colores: Map()},
        ; Liquid Glass: el material esta en vidrio.ahk. Tiene dos juegos de colores:
        ; "colores" sobre vidrio oscuro y "coloresClaro" sobre vidrio claro
        {id: "glass", n: "Liquid Glass", d: "Vidrio de Apple: refracta lo que hay detrás y se adapta al fondo.", radio: 1.45
            , vidrio: true, desenfoque: 5, fondo: 0, borde: 0
            , colores: Map(0xFFF4F4F5, 0xFFFFFFFF, 0xFFE4E4E7, 0xF5FFFFFF, 0xFFD4D4D8, 0xEBFFFFFF, 0xFFA1A1AA, 0xDDFFFFFF
                , 0xFF8B8B93, 0xC8FFFFFF, 0xFF71717A, 0xA8FFFFFF, 0xFF5B5B63, 0x8CFFFFFF
                , 0x14FFFFFF, 0x2EFFFFFF, 0x1FFFFFFF, 0x38FFFFFF, 0x1CFFFFFF, 0x38FFFFFF, 0x26FFFFFF, 0x38FFFFFF, 0x24FFFFFF, 0x38FFFFFF
                , 0xFF131316, 0xFF2A2A30)
            , coloresClaro: Map(0xFFF4F4F5, 0xF20B0B0F, 0xFFE4E4E7, 0xEB0B0B0F, 0xFFD4D4D8, 0xE00B0B0F, 0xFFA1A1AA, 0xC70B0B0F
                , 0xFF8B8B93, 0xAD0B0B0F, 0xFF71717A, 0x940B0B0F, 0xFF5B5B63, 0x7A0B0B0F
                , 0x14FFFFFF, 0x1A000000, 0x1FFFFFFF, 0x26000000, 0x1CFFFFFF, 0x26000000, 0x26FFFFFF, 0x2E000000, 0x24FFFFFF, 0x26000000
                , 0xFF60A5FA, 0xFF1D4ED8, 0xFF4ADE80, 0xFF15803D, 0xFFFBBF24, 0xFFB45309, 0xFFF87171, 0xFFB91C1C
                , 0xFF34D399, 0xFF047857, 0xFFA78BFA, 0xFF6D28D9, 0xFF22D3EE, 0xFF0E7490, 0xFFF472B6, 0xFFBE185D
                , 0xFF131316, 0xFFE9E9EE)},
        {id: "mica", n: "Mica", d: "Windows 11: toma el color de tu fondo de pantalla, esquinas pequeñas.", radio: 0.45
            , mica: true, saturacion: 1.25, luz: 0, desenfoque: 30, fondo: 0xC41F1F23, borde: 0x30FFFFFF
            , colores: Map(0x14FFFFFF, 0x24FFFFFF, 0xFF5B5B63, 0xFF7A7A82, 0xFF131316, 0xFF2A2A2E)},
        {id: "claro", n: "Claro", d: "Blanco y limpio, como los widgets del iPhone.", radio: 1.25
            , fondo: 0xF7F7F7FA, borde: 0x1A000000
            , colores: Map(0xFFF4F4F5, 0xFF18181B, 0xFFE4E4E7, 0xFF27272A, 0xFFD4D4D8, 0xFF3F3F46, 0xFFA1A1AA, 0xFF52525B
                , 0xFF8B8B93, 0xFF6B6B73, 0xFF71717A, 0xFF8A8A92, 0xFF5B5B63, 0xFFA1A1AA
                , 0x14FFFFFF, 0x14000000, 0x1FFFFFFF, 0x1F000000, 0x1CFFFFFF, 0x1C000000, 0x24FFFFFF, 0x24000000, 0x26FFFFFF, 0x26000000
                , 0xFF60A5FA, 0xFF2563EB, 0xFF4ADE80, 0xFF16A34A, 0xFFFBBF24, 0xFFD97706, 0xFFF87171, 0xFFDC2626
                , 0xFF34D399, 0xFF059669, 0xFFA78BFA, 0xFF7C3AED, 0xFF22D3EE, 0xFF0891B2, 0xFFF472B6, 0xFFDB2777
                , 0xFF131316, 0xFFF7F7FA, 0xFFE5E7EB, 0xFFCBD5E1)},
        {id: "neon", n: "Neón", d: "Cyberpunk: negro con bordes que brillan en cian y magenta.", radio: 0.7
            , fondo: 0xF507070F, neon: [0xFF00E5FF, 0xFFFF2BD6], borde: 0
            , colores: Map(0xFF60A5FA, 0xFF00E5FF, 0xFF3B82F6, 0xFFFF2BD6, 0xFF4ADE80, 0xFF39FF88, 0xFF34D399, 0xFF00FFC6
                , 0xFFA78BFA, 0xFFE040FB, 0xFFF472B6, 0xFFFF2BD6, 0xFF22D3EE, 0xFF00E5FF, 0xFFFBBF24, 0xFFFFE600, 0xFFF87171, 0xFFFF3860
                , 0xFF8B8B93, 0xFF8A8FB8, 0xFF5B5B63, 0xFF4A4E70, 0xFFA1A1AA, 0xFFB4B8E0
                , 0x14FFFFFF, 0x2200E5FF, 0x1FFFFFFF, 0x3300E5FF, 0x1CFFFFFF, 0x3300E5FF, 0x26FFFFFF, 0x3300E5FF, 0xFF131316, 0xFF07070F)},
        {id: "amoled", n: "AMOLED", d: "Negro puro, sin bordes. Ideal para pantallas OLED.", radio: 1
            , fondo: 0xFF000000, borde: 0
            , colores: Map(0x14FFFFFF, 0x1FFFFFFF, 0xFF131316, 0xFF000000)},
        {id: "material", n: "Material You", d: "Android: tonos suaves y esquinas muy redondas.", radio: 1.55
            , fondo: 0xF5211F26, borde: 0
            , colores: Map(0xFFF4F4F5, 0xFFE6E0E9, 0xFFE4E4E7, 0xFFE6E0E9, 0xFF8B8B93, 0xFF948F99, 0xFFA1A1AA, 0xFFCAC4D0, 0xFF5B5B63, 0xFF6F6A75
                , 0xFF60A5FA, 0xFFD0BCFF, 0xFF3B82F6, 0xFF6750A4, 0xFF4ADE80, 0xFFB5E8A0, 0xFF34D399, 0xFF9CD3C2, 0xFFA78BFA, 0xFFEFB8C8
                , 0xFF22D3EE, 0xFFA8C7FA, 0xFFFBBF24, 0xFFF2C46B, 0xFFF87171, 0xFFF2B8B5, 0xFFF472B6, 0xFFEFB8C8
                , 0x14FFFFFF, 0x1FD0BCFF, 0x1FFFFFFF, 0x2ED0BCFF, 0x1CFFFFFF, 0x2ED0BCFF, 0x26FFFFFF, 0x2ED0BCFF, 0xFF131316, 0xFF211F26)}
    ]
    return lista
}

; El tema que se esta dibujando (el elegido, o el de una vista previa)
TemaW() {
    for t in TemasLista()
        if (t.id = (gTemaDibujo != "" ? gTemaDibujo : gTemaW))
            return t
    return TemasLista()[1]
}

; Pincel() y Lapiz() pasan cada color por aqui
ColorTema(c) {
    if gSinTema
        return c
    t := TemaW()
    mapa := (gVidrioClaro && t.HasOwnProp("coloresClaro")) ? t.coloresClaro : t.colores
    return mapa.Has(c) ? mapa[c] : c
}

; ---------------- Fondo de una tarjeta ----------------
; radioPx: el redondeo ya en pixeles (las pildoras pasan su alto / 2)
FondoTarjeta(st, radioPx) {
    t := TemaW(), gfx := st.gfx, k := st.HasOwnProp("k") ? st.k : 1
    if t.HasOwnProp("vidrio") {               ; Liquid Glass (vidrio.ahk)
        VidrioFondo(st, radioPx, t)
        return
    }
    VidrioQuitar(st)                          ; deja de ser vidrio: vuelve a salir en las capturas
    DllCall("gdiplus\GdipGraphicsClear", "Ptr", gfx, "UInt", 0)
    ruta := RutaRedondeada(0.5, 0.5, st.ancho - 1, st.alto - 1, radioPx)
    if t.HasOwnProp("tecla") {                ; una tecla grande: el canto oscuro abajo y la cara encima
        TemaRellenar(gfx, ruta, 0xFF141518)
        DllCall("gdiplus\GdipDeletePath", "Ptr", ruta)
        canto := Round(5 * k)
        ruta := RutaRedondeada(0.5, 0.5, st.ancho - 1, st.alto - 1 - canto, radioPx)
        TemaRellenarDegradado(gfx, ruta, 0, st.alto - canto, 0xFF323338, 0xFF28292E)
        pe := 0
        DllCall("gdiplus\GdipCreatePen1", "UInt", 0x16FFF6E8, "Float", 1, "Int", 2, "Ptr*", &pe)
        DllCall("gdiplus\GdipDrawPath", "Ptr", gfx, "Ptr", pe, "Ptr", ruta)
        DllCall("gdiplus\GdipDeletePen", "Ptr", pe)
        DllCall("gdiplus\GdipDeletePath", "Ptr", ruta)
        return
    }
    if t.HasOwnProp("mica") {                 ; el fondo de pantalla desenfocado, con la forma de la tarjeta
        img := 0
        try img := TemaFondoVidrio(st, t)
        if img {
            br := 0
            DllCall("gdiplus\GdipCreateTexture", "Ptr", img, "Int", 0, "Ptr*", &br)
            DllCall("gdiplus\GdipFillPath", "Ptr", gfx, "Ptr", br, "Ptr", ruta)
            DllCall("gdiplus\GdipDeleteBrush", "Ptr", br)
            DllCall("gdiplus\GdipDisposeImage", "Ptr", img)
        }
    }
    TemaRellenar(gfx, ruta, t.fondo)
    if t.HasOwnProp("neon") {
        ; neon: el borde brilla de cian a magenta
        for par in [[7 * k, 0x22], [3.5 * k, 0x48], [1.4 * k, 0xFF]]
            TemaBordeHorizontal(gfx, ruta, st.ancho, (par[2] << 24) | (t.neon[1] & 0xFFFFFF), (par[2] << 24) | (t.neon[2] & 0xFFFFFF), par[1])
    }
    if t.borde {
        pe := 0
        DllCall("gdiplus\GdipCreatePen1", "UInt", t.borde, "Float", 1, "Int", 2, "Ptr*", &pe)
        DllCall("gdiplus\GdipDrawPath", "Ptr", gfx, "Ptr", pe, "Ptr", ruta)
        DllCall("gdiplus\GdipDeletePen", "Ptr", pe)
    }
    DllCall("gdiplus\GdipDeletePath", "Ptr", ruta)
}

TemaRellenar(gfx, ruta, argb) {
    br := 0
    DllCall("gdiplus\GdipCreateSolidFill", "UInt", argb, "Ptr*", &br)
    DllCall("gdiplus\GdipFillPath", "Ptr", gfx, "Ptr", br, "Ptr", ruta)
    DllCall("gdiplus\GdipDeleteBrush", "Ptr", br)
}

TemaDegradado(x1, y1, x2, y2, c1, c2) {
    p1 := Buffer(8), p2 := Buffer(8), lb := 0
    NumPut("Float", x1, p1, 0), NumPut("Float", y1, p1, 4)
    NumPut("Float", x2, p2, 0), NumPut("Float", y2, p2, 4)
    DllCall("gdiplus\GdipCreateLineBrush", "Ptr", p1, "Ptr", p2, "UInt", c1, "UInt", c2, "Int", 3, "Ptr*", &lb)   ; 3 = sin repetir
    return lb
}

TemaRellenarDegradado(gfx, ruta, y1, y2, c1, c2) {
    lb := TemaDegradado(0, y1 - 1, 0, y2 + 1, c1, c2)
    DllCall("gdiplus\GdipFillPath", "Ptr", gfx, "Ptr", lb, "Ptr", ruta)
    DllCall("gdiplus\GdipDeleteBrush", "Ptr", lb)
}

TemaBordeHorizontal(gfx, ruta, ancho, c1, c2, grosor) {
    lb := TemaDegradado(-1, 0, ancho + 1, 0, c1, c2), pe := 0
    DllCall("gdiplus\GdipCreatePen2", "Ptr", lb, "Float", grosor, "Int", 2, "Ptr*", &pe)
    DllCall("gdiplus\GdipDrawPath", "Ptr", gfx, "Ptr", pe, "Ptr", ruta)
    DllCall("gdiplus\GdipDeletePen", "Ptr", pe)
    DllCall("gdiplus\GdipDeleteBrush", "Ptr", lb)
}

TemaUsaFondo(t) => t.HasOwnProp("vidrio") || t.HasOwnProp("mica")

; ---------------- Fondo de pantalla desenfocado (Mica) ----------------
; Imagen del tamano de la tarjeta con el pedazo de fondo de pantalla que
; queda detras, desenfocado y con mas color. (En las vistas previas se usa
; st.fondoVidrio, que ya viene desenfocado.)
TemaFondoVidrio(st, t) {
    if st.HasOwnProp("fondoVidrio") {
        fuente := st.fondoVidrio, sx := 0, sy := 0, sw := st.ancho, sh := st.alto
    } else {
        viejo := DllCall("SetThreadDpiAwarenessContext", "Ptr", -4, "Ptr")
        try {
            n := MonitorDePunto(st.x + st.ancho // 2, st.y + st.alto // 2)
            f := TemaFondoMonitor(n, t.desenfoque)
        } finally {
            if viejo
                DllCall("SetThreadDpiAwarenessContext", "Ptr", viejo, "Ptr")
        }
        if !f
            return 0
        fuente := f.bmp, sx := (st.x - f.l) / f.esc, sy := (st.y - f.t) / f.esc, sw := st.ancho / f.esc, sh := st.alto / f.esc
    }
    img := 0, g := 0, ia := 0
    DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", st.ancho, "Int", st.alto, "Int", 0, "Int", 0x26200A, "Ptr", 0, "Ptr*", &img)
    DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", img, "Ptr*", &g)
    DllCall("gdiplus\GdipSetInterpolationMode", "Ptr", g, "Int", 7)                     ; bicubica: se ve suave al agrandar
    DllCall("gdiplus\GdipSetPixelOffsetMode", "Ptr", g, "Int", 4)
    DllCall("gdiplus\GdipCreateImageAttributes", "Ptr*", &ia)
    DllCall("gdiplus\GdipSetImageAttributesWrapMode", "Ptr", ia, "Int", 4, "UInt", 0, "Int", 0)   ; sin bordes raros en las orillas
    DllCall("gdiplus\GdipSetImageAttributesColorMatrix", "Ptr", ia, "Int", 0, "Int", 1, "Ptr", MatrizColor(t.saturacion, t.luz), "Ptr", 0, "Int", 0)
    DllCall("gdiplus\GdipDrawImageRectRect", "Ptr", g, "Ptr", fuente, "Float", 0, "Float", 0, "Float", st.ancho, "Float", st.alto
        , "Float", sx, "Float", sy, "Float", sw, "Float", sh, "Int", 2, "Ptr", ia, "Ptr", 0, "Ptr", 0)
    DllCall("gdiplus\GdipDisposeImageAttributes", "Ptr", ia)
    DllCall("gdiplus\GdipDeleteGraphics", "Ptr", g)
    return img
}

; Saturacion (1 = igual) y luz (0 = igual, 0.1 = un poco mas claro)
MatrizColor(sat, luz) {
    m := Buffer(100, 0)
    a := (1 - sat) * 0.3086, b := (1 - sat) * 0.6094, c := (1 - sat) * 0.0820
    for i, v in [a + sat, a, a, 0, 0,  b, b + sat, b, 0, 0,  c, c, c + sat, 0, 0,  0, 0, 0, 1, 0,  luz, luz, luz, 0, 1]
        NumPut("Float", v, m, (i - 1) * 4)
    return m
}

MonitorDePunto(x, y) {
    loop MonitorGetCount() {
        MonitorGet(A_Index, &l, &t, &r, &b)
        if (x >= l && x < r && y >= t && y < b)
            return A_Index
    }
    return MonitorGetPrimary()
}

; El fondo de pantalla de un monitor, chiquito (1/8) y ya desenfocado.
; Se guarda y solo se vuelve a hacer si cambias el fondo o la pantalla.
TemaFondoMonitor(n, radio) {
    static cache := Map(), listo := false
    if !listo {                               ; Windows avisa cuando cambias el fondo de pantalla
        OnMessage(0x1A, (w, *) => (w = 0x14 ? SetTimer(TemaFondoCambio, -800) : ""))
        listo := true
    }
    if (n = "limpiar") {
        for k, f in cache
            DllCall("gdiplus\GdipDisposeImage", "Ptr", f.bmp)
        cache := Map()
        return
    }
    MonitorGet(n, &l, &t, &r, &b)
    pt := TemaPapelTapiz()
    hora := ""
    try hora := FileGetTime(pt.ruta)
    clave := pt.ruta "|" hora "|" pt.pos "|" pt.color "|" l "," t "," r "," b "|" radio
    if (cache.Has(n) && cache[n].clave = clave)
        return cache[n]
    if cache.Has(n)
        DllCall("gdiplus\GdipDisposeImage", "Ptr", cache[n].bmp)
    esc := 8, mw := r - l, mh := b - t, sw := Ceil(mw / esc), sh := Ceil(mh / esc)
    bmp := 0, g := 0, img := 0
    DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", sw, "Int", sh, "Int", 0, "Int", 0x26200A, "Ptr", 0, "Ptr*", &bmp)
    DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", bmp, "Ptr*", &g)
    DllCall("gdiplus\GdipSetInterpolationMode", "Ptr", g, "Int", 7)
    c := pt.color                             ; COLORREF (BGR) a ARGB
    DllCall("gdiplus\GdipGraphicsClear", "Ptr", g, "UInt", 0xFF000000 | ((c & 0xFF) << 16) | (c & 0xFF00) | ((c >> 16) & 0xFF))
    if (pt.ruta != "" && FileExist(pt.ruta))
        DllCall("gdiplus\GdipCreateBitmapFromFile", "WStr", pt.ruta, "Ptr*", &img)
    if img {
        iw := 0, ih := 0
        DllCall("gdiplus\GdipGetImageWidth", "Ptr", img, "UInt*", &iw)
        DllCall("gdiplus\GdipGetImageHeight", "Ptr", img, "UInt*", &ih)
        if (iw && ih) {
            ; 0 centrar, 1 mosaico, 2 estirar, 3 ajustar, 4 rellenar, 5 expandir
            e := (pt.pos = 2) ? 0 : (pt.pos = 3) ? Min(mw / iw, mh / ih) : (pt.pos = 0 || pt.pos = 1) ? 1 : Max(mw / iw, mh / ih)
            dw := (pt.pos = 2) ? mw : iw * e, dh := (pt.pos = 2) ? mh : ih * e
            if (pt.pos = 1) {
                y := 0
                while (y < mh) {
                    x := 0
                    while (x < mw) {
                        DllCall("gdiplus\GdipDrawImageRect", "Ptr", g, "Ptr", img, "Float", x / esc, "Float", y / esc, "Float", iw / esc, "Float", ih / esc)
                        x += iw
                    }
                    y += ih
                }
            } else
                DllCall("gdiplus\GdipDrawImageRect", "Ptr", g, "Ptr", img, "Float", (mw - dw) / 2 / esc, "Float", (mh - dh) / 2 / esc, "Float", dw / esc, "Float", dh / esc)
        }
        DllCall("gdiplus\GdipDisposeImage", "Ptr", img)
    }
    DllCall("gdiplus\GdipDeleteGraphics", "Ptr", g)
    Desenfocar(bmp, radio / esc * 2)
    cache[n] := {bmp: bmp, l: l, t: t, esc: esc, clave: clave}
    return cache[n]
}

TemaFondoCambio() {
    TemaFondoMonitor("limpiar", 0)
    if TemaUsaFondo(TemaW())
        RedibujarTarjetas()
}

; Ruta del fondo de pantalla, como se acomoda y el color de relleno
TemaPapelTapiz() {
    static ultimo := 0, cuando := 0
    if (ultimo && A_TickCount - cuando < 20000)
        return ultimo
    ruta := "", pos := 4, color := 0
    try {
        dw := ComObject("{C2CF3110-460E-4FC1-B9D0-8A1C0C9CC4BD}", "{B92B56A9-8B55-4E14-9A89-0199BBB6F93B}")   ; IDesktopWallpaper
        p := 0
        ComCall(4, dw, "Ptr", 0, "Ptr*", &p)              ; GetWallpaper (el mismo en todas las pantallas)
        if p {
            ruta := StrGet(p, "UTF-16")
            DllCall("ole32\CoTaskMemFree", "Ptr", p)
        }
        ComCall(11, dw, "Int*", &pos)                     ; GetPosition
        ComCall(9, dw, "UInt*", &color)                   ; GetBackgroundColor
    }
    if (ruta = "" || !FileExist(ruta))                    ; presentacion, Spotlight o uno por pantalla
        ruta := A_AppData "\Microsoft\Windows\Themes\TranscodedWallpaper"
    ultimo := {ruta: ruta, pos: pos, color: color}, cuando := A_TickCount
    return ultimo
}

; Desenfoque gaussiano de GDI+ (si no esta, se deja como esta: igual ya viene achicado)
Desenfocar(bmp, radio) {
    static guid := 0
    if !guid {
        guid := Buffer(16)
        DllCall("ole32\CLSIDFromString", "Str", "{633C80A4-1843-482B-9EF2-BE2834C5FDD4}", "Ptr", guid)   ; BlurEffectGuid
    }
    ef := 0
    try {
        if (A_PtrSize = 8)
            DllCall("gdiplus\GdipCreateEffect", "Ptr", guid, "Ptr*", &ef)
        else
            DllCall("gdiplus\GdipCreateEffect", "UInt", NumGet(guid, 0, "UInt"), "UInt", NumGet(guid, 4, "UInt"), "UInt", NumGet(guid, 8, "UInt"), "UInt", NumGet(guid, 12, "UInt"), "Ptr*", &ef)
    }
    if !ef
        return false
    par := Buffer(8, 0)
    NumPut("Float", Min(255, Max(1, radio)), par, 0), NumPut("Int", 0, par, 4)
    DllCall("gdiplus\GdipSetEffectParameters", "Ptr", ef, "Ptr", par, "UInt", 8)
    r := DllCall("gdiplus\GdipBitmapApplyEffect", "Ptr", bmp, "Ptr", ef, "Ptr", 0, "Int", 0, "Ptr", 0, "Ptr", 0)
    DllCall("gdiplus\GdipDeleteEffect", "Ptr", ef)
    return r = 0
}

; ---------------- Cambiar de tema ----------------
CambiarTemaW(id) {
    global gTemaW
    gTemaW := id
    try IniWrite(id, CFG, "General", "TemaWidgets")
    RedibujarTarjetas()
}

RedibujarTarjetas() {
    for id, w in gWidgets {
        try {
            switch id {
                case "reloj":      TickReloj()
                case "calendario": w.dia := "", TickCalendario()
                case "clima":      ClimaDibujar(w)
                case "buds":       BtRedibujar()
            }
        }
    }
    if gRec
        try RecursosTick()
    if gTimer
        try DibujarTimer()
}

; =====================================================================
;  VENTANA "Diseño": galería con una vista previa de cada tema
; =====================================================================
AbrirDiseno(*) {
    static d := 0
    if d {
        try {
            WinActivate(d.Hwnd)
            return
        }
    }
    dueno := gCfgGui ? "+Owner" gCfgGui.Hwnd " " : ""
    d := Gui(dueno "-MinimizeBox -MaximizeBox", "Diseño de los widgets")
    d.BackColor := C_BG
    d.MarginX := 22, d.MarginY := 18
    BarraOscura(d)
    d.SetFont("s15 w700 c" C_TXT, FUENTE)
    d.Add("Text", "x22 y16 w600 Background" C_BG, "Diseño de los widgets")
    d.SetFont("s9 w400 c" C_MUTED)
    d.Add("Text", "x22 y48 w880 Background" C_BG, "Cómo se ven las tarjetas en pantalla: reloj, calendario, clima, audífonos, monitor de recursos, temporizador y hoja de teclas. Haz clic en uno y se cambia al instante.")
    COLS := 4, PW := 214, PH := 136, SEPX := 14
    fotos := Map(), nombres := Map(), botones := []
    for i, t in TemasLista() {
        c := Mod(i - 1, COLS), f := (i - 1) // COLS
        x := 22 + c * (PW + SEPX), y := 80 + f * (PH + 74)
        pic := d.Add("Text", Format("x{} y{} w{} h{} +0xE", x, y, PW, PH))
        pic.OnEvent("Click", ElegirTema.Bind(t.id))
        fotos[t.id] := pic
        d.SetFont("s10 w700 c" C_TXT)
        nom := d.Add("Text", Format("x{} y{} w{} Background{}", x, y + PH + 6, PW, C_BG), t.n)
        nom.OnEvent("Click", ElegirTema.Bind(t.id))
        nombres[t.id] := nom
        d.SetFont("s8 w400 c" C_MUTED)
        d.Add("Text", Format("x{} y{} w{} h32 Background{}", x, y + PH + 26, PW, C_BG), t.d)
    }
    filas := Ceil(TemasLista().Length / COLS)
    yb := 80 + filas * (PH + 74) + 4
    d.SetFont("s9 w400 c" C_MUTED)
    d.Add("Text", Format("x22 y{} w600 Background{}", yb + 8, C_BG), "Liquid Glass refracta lo que hay detrás (no sale en capturas ni en OBS). Mica usa tu fondo de pantalla.")
    d.SetFont("s10 w600")
    botones.Push(Boton(d, Format("x{} y{} w120 h34", 22 + COLS * (PW + SEPX) - SEPX - 120, yb), "Listo", (*) => Cerrar(), true))
    d.OnEvent("Close", (*) => Cerrar())
    d.OnEvent("Escape", (*) => Cerrar())
    Pintar()
    d.Show()

    ElegirTema(id, *) {
        CambiarTemaW(id)
        Pintar()
    }

    Pintar() {
        for id, pic in fotos {
            PonerVistaPrevia(pic, id, PW, PH, id = gTemaW)
            for t in TemasLista()
                if (t.id = id)
                    nombres[id].Text := t.n (id = gTemaW ? "   ✓ en uso" : "")
        }
    }

    Cerrar() {
        for b in botones
            try gHoverMap.Delete(b.Hwnd)
        try d.Destroy()
        d := 0
    }
}

; Dibuja una tarjeta de ejemplo con ese tema sobre un fondo de colores
PonerVistaPrevia(pic, id, PW, PH, elegido) {
    global gTemaDibujo, gVidrioClaro
    Critical
    GdipIniciar()
    s := A_ScreenDPI / 96
    W := Round(PW * s), H := Round(PH * s)
    bmp := 0, gfx := 0
    DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", W, "Int", H, "Int", 0, "Int", 0x26200A, "Ptr", 0, "Ptr*", &bmp)
    DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", bmp, "Ptr*", &gfx)
    DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", gfx, "Int", 4)
    DllCall("gdiplus\GdipSetPixelOffsetMode", "Ptr", gfx, "Int", 2)
    DllCall("gdiplus\GdipSetTextRenderingHint", "Ptr", gfx, "Int", 4)
    ; "fondo de pantalla": degradado con dos manchas de color
    marco := RutaRedondeada(0, 0, W, H, 12 * s)
    TemaRellenarDegradado(gfx, marco, 0, H, 0xFF3B2A6B, 0xFF0F3B5C)
    for mancha in [[-0.15, -0.2, 0.75, 0xA0F97316], [0.55, 0.35, 0.8, 0x9022D3EE], [0.2, 0.55, 0.5, 0x80EC4899]]
        DibujarMancha(gfx, W * mancha[1], H * mancha[2], W * mancha[3], mancha[4])
    gTemaDibujo := id
    try {
        t := TemaW(), k := s * 0.82
        cw := Round(W * 0.72), ch := Round(H * 0.70), cx := (W - cw) // 2, cy := (H - ch) // 2
        ; la tarjeta se dibuja aparte y luego se pega encima, igual que en pantalla
        cb := 0, cg := 0
        DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", cw, "Int", ch, "Int", 0, "Int", 0x26200A, "Ptr", 0, "Ptr*", &cb)
        DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", cb, "Ptr*", &cg)
        DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", cg, "Int", 4)
        DllCall("gdiplus\GdipSetTextRenderingHint", "Ptr", cg, "Int", 4)
        st := {gfx: cg, ancho: cw, alto: ch, k: k}
        if t.HasOwnProp("vidrio") {           ; lo que hay "detras" en la vista previa, con margen para la refraccion
            M := Round(12 * k)
            st.capturaVidrio := VidrioRecorte(bmp, cx - M, cy - M, cw + 2 * M, ch + 2 * M)
        } else if TemaUsaFondo(t) {           ; el pedazo de "fondo de pantalla" de la vista previa, desenfocado
            fv := 0, fg := 0
            DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", cw, "Int", ch, "Int", 0, "Int", 0x26200A, "Ptr", 0, "Ptr*", &fv)
            DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", fv, "Ptr*", &fg)
            DllCall("gdiplus\GdipDrawImageRectRectI", "Ptr", fg, "Ptr", bmp, "Int", 0, "Int", 0, "Int", cw, "Int", ch, "Int", cx, "Int", cy, "Int", cw, "Int", ch, "Int", 2, "Ptr", 0, "Ptr", 0, "Ptr", 0)
            DllCall("gdiplus\GdipDeleteGraphics", "Ptr", fg)
            Desenfocar(fv, t.desenfoque * s)
            st.fondoVidrio := fv
        }
        FondoTarjeta(st, 18 * k * t.radio)
        if st.HasOwnProp("fondoVidrio")
            DllCall("gdiplus\GdipDisposeImage", "Ptr", st.fondoVidrio)
        if st.HasOwnProp("capturaVidrio")
            DllCall("gdiplus\GdipDisposeImage", "Ptr", st.capturaVidrio.bmp)
        fo := Fuentes(k), pad := 14 * k
        DibujarTexto(cg, Chr(0xE7F6), pad, 9 * k, 16 * k, 16 * k, fo.ico, 0xFF60A5FA, fo.izq)
        DibujarTexto(cg, "Inalámbricos", pad + 20 * k, 9 * k, 100 * k, 16 * k, fo.tit, 0xFF8B8B93, fo.izq)
        DibujarTexto(cg, "12:45", pad - 2 * k, 26 * k, 110 * k, 44 * k, fo.reloj, 0xFFF4F4F5, fo.izq)
        DibujarTexto(cg, "Redmi Buds 6", pad, 70 * k, cw - 2 * pad, 16 * k, fo.sub, 0xFFA1A1AA, fo.izq)
        DibujarTexto(cg, "85%", cw - pad - 60 * k, 34 * k, 60 * k, 20 * k, fo.chip, 0xFF4ADE80, fo.der)
        RedondeadoW(cg, pad, ch - 16 * k, cw - 2 * pad, 4 * k, 2 * k, 0x1FFFFFFF)
        RedondeadoW(cg, pad, ch - 16 * k, (cw - 2 * pad) * 0.62, 4 * k, 2 * k, 0xFF60A5FA)
        DllCall("gdiplus\GdipDrawImageRectI", "Ptr", gfx, "Ptr", cb, "Int", cx, "Int", cy, "Int", cw, "Int", ch)
        DllCall("gdiplus\GdipDeleteGraphics", "Ptr", cg)
        DllCall("gdiplus\GdipDisposeImage", "Ptr", cb)
    } finally
        gTemaDibujo := "", gVidrioClaro := false
    if elegido {
        pe := 0
        DllCall("gdiplus\GdipCreatePen1", "UInt", 0xFF3B82F6, "Float", 3 * s, "Int", 2, "Ptr*", &pe)
        borde := RutaRedondeada(1.5 * s, 1.5 * s, W - 3 * s, H - 3 * s, 11 * s)
        DllCall("gdiplus\GdipDrawPath", "Ptr", gfx, "Ptr", pe, "Ptr", borde)
        DllCall("gdiplus\GdipDeletePen", "Ptr", pe)
        DllCall("gdiplus\GdipDeletePath", "Ptr", borde)
    }
    DllCall("gdiplus\GdipDeletePath", "Ptr", marco)
    hbm := 0
    DllCall("gdiplus\GdipCreateHBITMAPFromBitmap", "Ptr", bmp, "Ptr*", &hbm, "UInt", 0xFF1E1F23)
    DllCall("gdiplus\GdipDeleteGraphics", "Ptr", gfx)
    DllCall("gdiplus\GdipDisposeImage", "Ptr", bmp)
    viejo := SendMessage(0x172, 0, hbm, pic)                ; STM_SETIMAGE
    if viejo
        DllCall("DeleteObject", "Ptr", viejo)
    if (SendMessage(0x173, 0, 0, pic) != hbm)
        DllCall("DeleteObject", "Ptr", hbm)
    Critical "Off"
}

; Mancha de color difusa (un circulo que se desvanece hacia afuera)
DibujarMancha(gfx, x, y, d, argb) {
    ruta := 0, br := 0
    DllCall("gdiplus\GdipCreatePath", "Int", 0, "Ptr*", &ruta)
    DllCall("gdiplus\GdipAddPathEllipse", "Ptr", ruta, "Float", x, "Float", y, "Float", d, "Float", d)
    DllCall("gdiplus\GdipCreatePathGradientFromPath", "Ptr", ruta, "Ptr*", &br)
    DllCall("gdiplus\GdipSetPathGradientCenterColor", "Ptr", br, "UInt", argb)
    n := 1, cero := Buffer(4, 0)
    DllCall("gdiplus\GdipSetPathGradientSurroundColorsWithCount", "Ptr", br, "Ptr", cero, "Int*", &n)
    DllCall("gdiplus\GdipFillPath", "Ptr", gfx, "Ptr", br, "Ptr", ruta)
    DllCall("gdiplus\GdipDeleteBrush", "Ptr", br)
    DllCall("gdiplus\GdipDeletePath", "Ptr", ruta)
}
