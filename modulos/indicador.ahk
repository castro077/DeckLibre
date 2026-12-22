; =====================================================================
;  DeckLibre  ·  indicador.ahk
;  Indicador en pantalla (pildora)
; =====================================================================

; =====================================================================
;  INDICADOR EN PANTALLA (pildora con barra)
; =====================================================================
OSD(texto, pct := "", color := "", icono := "", duracion := 1500, forzar := false) {
    global gPildora
    if (!gOSD && !forzar)
        return
    ; una tecla ancha: la cara carbon y abajo su canto; el color del aviso va en el icono y la barra
    W := 340, H := 78, BW := 254, CARA := "2A2B30"
    if !gPildora {
        g := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x20")
        g.BackColor := CARA
        g.MarginX := 0, g.MarginY := 0
        g.SetFont("s20", "Segoe MDL2 Assets")
        ico := g.Add("Text", "x18 y0 w40 h" (H - 5) " +0x200 Center Background" CARA, "")
        g.SetFont("s12 w600 c" C_TXT, FUENTE)
        tit := g.Add("Text", "x68 y14 w180 h24 +0x80 +0x4000 Background" CARA, "")
        g.SetFont("s19 w600 c" C_TXT, FUENTE)
        pc := g.Add("Text", "x248 y6 w74 h36 +0x200 Right Background" CARA, "")
        track := g.Add("Text", "x68 y48 w" BW " h6 Background3A3B41")
        fill := g.Add("Text", "x68 y48 w10 h6 Background60A5FA")
        g.Add("Text", "x0 y" (H - 5) " w" W " h5 Background" C_CANTO)
        gPildora := {g: g, ico: ico, tit: tit, pct: pc, track: track, fill: fill, alpha: 0, visible: false, region: false}
    }
    acento := (color != "") ? color : "60A5FA"
    if (icono = "")
        icono := (pct != "") ? IconoVolumen(pct) : Chr(0xE946)
    gPildora.ico.SetFont("c" acento)
    gPildora.ico.Text := icono
    gPildora.tit.Text := texto
    conBarra := (pct != "")
    gPildora.pct.Visible := conBarra
    gPildora.track.Visible := conBarra
    gPildora.fill.Visible := conBarra && pct > 0
    if conBarra {
        gPildora.tit.Move(, 14, 180)
        gPildora.pct.Text := pct "%"
        gPildora.fill.Opt("Background" acento)
        gPildora.fill.Move(, , Max(4, Round(BW * pct / 100)))
        gPildora.fill.Redraw()
    } else {
        gPildora.tit.Move(, 25, BW)
    }

    esc := A_ScreenDPI / 96
    MonitorGetWorkArea(MonitorGetPrimary(), &l, &t, &r, &b)
    x := l + ((r - l) - Round(W * esc)) // 2
    y := b - Round((H + 60) * esc)

    SetTimer(OsdPasoSalida, 0)
    if !gPildora.visible {
        WinSetTransparent(0, gPildora.g.Hwnd)
        gPildora.g.Show("NA x" x " y" y " w" W " h" H)
        if !gPildora.region {
            WinSetRegion("0-0 w" Round(W * esc) " h" Round(H * esc) " R" Round(22 * esc) "-" Round(22 * esc), gPildora.g.Hwnd)   ; esquinas de tecla, no de pastilla
            gPildora.region := true
        }
        for a in [70, 140, 200]
            WinSetTransparent(a, gPildora.g.Hwnd), Sleep(12)
        gPildora.visible := true
    }
    gPildora.alpha := 242
    WinSetTransparent(gPildora.alpha, gPildora.g.Hwnd)
    SetTimer(OsdIniciarSalida, -duracion)
}

IconoVolumen(p) => Chr(p = 0 ? 0xE992 : p < 34 ? 0xE993 : p < 67 ? 0xE994 : 0xE995)

OsdIniciarSalida() => SetTimer(OsdPasoSalida, 25)

OsdPasoSalida() {
    if !gPildora
        return
    gPildora.alpha -= 30
    if (gPildora.alpha <= 0) {
        SetTimer(OsdPasoSalida, 0)
        gPildora.g.Hide()
        gPildora.visible := false
        return
    }
    WinSetTransparent(gPildora.alpha, gPildora.g.Hwnd)
}

NombreBonito(exe) {
    static conocidos := Map("obs64.exe", "OBS", "msedge.exe", "Edge", "code.exe", "VS Code", "chrome.exe", "Chrome", "spotify.exe", "Spotify", "discord.exe", "Discord", "vlc.exe", "VLC", "firefox.exe", "Firefox")
    e := StrLower(Trim(exe))
    if conocidos.Has(e)
        return conocidos[e]
    n := RegExReplace(Trim(exe), "i)\.exe$")
    return StrUpper(SubStr(n, 1, 1)) SubStr(n, 2)
}
