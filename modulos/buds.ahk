; =====================================================================
;  DeckLibre  ·  buds.ahk
;  Control de Xiaomi para Redmi Buds 6 (y otros Redmi / Xiaomi Buds que
;  lo tengan): batería de cada audífono y del estuche, cancelación de ruido,
;  transparencia, ecualizador y "buscar audífonos".
;  Lo que sirve con cualquier marca (lista, batería de Windows, conectar,
;  widget) está en bluetooth.ahk.
;
;  LICENCIA: este archivo es AGPL-3.0 (no MIT como el resto de DeckLibre).
;  El protocolo está portado de Gadgetbridge (devices/redmibuds),
;  https://codeberg.org/Freeyourgadget/Gadgetbridge, que es AGPL-3.0.
;
;  Los audífonos tienen un canal RFCOMM con el UUID de Xiaomi 0xFD2D.
;  Cada mensaje es:
;    FE DC BA | tipo | opcode | largo (2 bytes) | [estado si es respuesta] | secuencia | datos | EF
;  Antes de aceptar comandos piden un desafío/respuesta con un SAFER+ modificado.
;  La conexión usa Winsock (AF_BTH) y avisa por mensajes de ventana:
;  nunca se queda esperando, así que no traba las teclas.
; =====================================================================

; Tipos de mensaje: C4 = pedido del PC, 04 = respuesta, C0/C7 = pedido/aviso de los audífonos
; Opcodes: 02 info, 08 modo de ruido, 09 info de uso, 0E estado (batería),
;          50/51 autenticación, F2 cambiar ajuste, F3 leer ajuste, F4 aviso de ajuste
; Ajustes: 07 ecualizador, 09 buscar audífonos, 0B nivel de cancelación / transparencia

BUDS_MSG() => 0x82B5          ; mensaje de ventana para los avisos del socket

BudsOpciones() => ["Rotar modo de ruido", "Cancelación de ruido / transparencia"
    , "Cancelación de ruido", "Transparencia", "Apagar (sin cancelación)"
    , "Rotar nivel de cancelación", "Cancelación: ligera", "Cancelación: equilibrada", "Cancelación: profunda"
    , "Transparencia: normal", "Transparencia: voz", "Transparencia: ambiente"
    , "Rotar ecualizador", "Ecualizador: estándar", "Ecualizador: graves", "Ecualizador: agudos", "Ecualizador: voz"
    , "Hacer sonar (buscar audífonos)"]

BudsNombreModo(m) => (m = 0) ? "Sin cancelación" : (m = 1) ? "Cancelación de ruido" : (m = 2) ? "Transparencia" : "—"

BudsNombreNivel(modo, v) {
    if (modo = 1)
        return (v = 0) ? "equilibrada" : (v = 1) ? "ligera" : (v = 2) ? "profunda" : (v = 3) ? "adaptativa" : ""
    if (modo = 2)
        return (v = 0) ? "normal" : (v = 1) ? "voz" : (v = 2) ? "ambiente" : ""
    return ""
}

BudsNombreEq(v) {
    static t := Map(0x00, "estándar", 0x15, "equilibrado", 0x06, "agudos", 0x05, "graves", 0x01, "voz", 0x07, "volumen", 0x0A, "personalizado")
    return (v != "" && t.Has(v)) ? t[v] : ""
}

BudsBat(b) => (b = 0xFF) ? {nivel: "", carga: false} : {nivel: b & 0x7F, carga: (b & 0x80) != 0}

; =====================================================================
;  CONEXION
; =====================================================================
BudsIniciar() {
    global gBuds
    if IsObject(gBuds)
        return
    gBuds := {sock: 0, fase: "", listo: false, rx: [], seq: 0, cola: [], sonando: false, avisoBat: 0
        , buscado: Trim(IniRead(CFG, "Buds", "Nombre", "")), nombre: "Redmi Buds", hex: "", fw: ""
        , estadoTxt: "Buscando…", fallos: Map(), sinControl: Map()}
    BudsReiniciarDatos()
    static ws := DllCall("LoadLibrary", "Str", "ws2_32", "Ptr")
    wsa := Buffer(512, 0)
    DllCall("ws2_32\WSAStartup", "UShort", 0x0202, "Ptr", wsa)
    OnMessage(BUDS_MSG(), BudsAlSocket, 5)
    OnExit((*) => BudsCerrarSocket())
    SetTimer(BudsVigilar, 15000)          ; se reconecta solo cuando vuelven a conectarse al PC
}

BudsReiniciarDatos() {
    b := gBuds
    b.izq := BudsBat(0xFF), b.der := BudsBat(0xFF), b.estuche := BudsBat(0xFF)
    b.modo := "", b.anc := "", b.trans := "", b.eq := ""
}

BudsVigilar() {
    if !gWidgets.Has("buds")             ; con el widget abierto ya lo revisa BtTick
        BudsAutoConectar(BtListaAudio())
}

; Si Windows ya conectó unos Redmi / Xiaomi Buds, se conecta también el control
BudsAutoConectar(lista) {
    if !(IsObject(gBuds) && gBuds.fase = "")
        return
    for d in lista
        if (d.conectado && BudsEsXiaomi(d.nombre) && !gBuds.sinControl.Has(d.hex)) {
            BudsConectarA(d)
            return
        }
}

; Nombre en [Buds] Nombre= del .ini, o cualquiera que empiece con "Redmi Buds" / "Xiaomi Buds"
BudsEsXiaomi(nombre) {
    buscado := IsObject(gBuds) ? gBuds.buscado : ""
    return (buscado != "") ? InStr(nombre, buscado) = 1 : RegExMatch(nombre, "i)^(Redmi|Xiaomi) Buds")
}

; aMano = true cuando lo pide una tecla: intenta aunque Windows diga que no están conectados
BudsConectar(aMano := false, nombre := "") {
    BudsIniciar()
    b := gBuds
    if (b.fase != "")
        return
    elegido := 0
    for d in BtListaAudio() {
        if !(nombre != "" ? InStr(d.nombre, nombre) = 1 : BudsEsXiaomi(d.nombre))
            continue
        if (b.sinControl.Has(d.hex) && !aMano)
            continue
        if (!elegido || (d.conectado && !elegido.conectado))
            elegido := d
    }
    if !elegido {
        BudsEstado(nombre != "" ? "No encontré «" nombre "»" : "No hay Redmi Buds emparejados")
        return
    }
    if (!elegido.conectado && !aMano) {
        BudsEstado("Desconectados")
        return
    }
    BudsConectarA(elegido)
}

BudsConectarA(dev) {
    b := gBuds
    b.nombre := dev.nombre, b.hex := dev.hex
    s := DllCall("ws2_32\socket", "Int", 32, "Int", 1, "Int", 3, "Ptr")     ; AF_BTH, SOCK_STREAM, RFCOMM
    if (s = -1) {
        BudsEstado("Bluetooth no disponible")
        Registrar("Redmi Buds: no se pudo crear el socket Bluetooth (" DllCall("ws2_32\WSAGetLastError", "Int") ")", "AVISO")
        return
    }
    ; SOCKADDR_BTH (empaquetado): familia, direccion, UUID del servicio, canal 0 = lo busca Windows
    addr := Buffer(30, 0)
    NumPut("UShort", 32, addr, 0)
    NumPut("Int64", dev.addr, addr, 2)
    DllCall("ole32\CLSIDFromString", "WStr", "{0000fd2d-0000-1000-8000-00805f9b34fb}", "Ptr", addr.Ptr + 10)
    DllCall("ws2_32\WSAAsyncSelect", "Ptr", s, "Ptr", A_ScriptHwnd, "UInt", BUDS_MSG(), "Int", 0x31)   ; leer, conectar, cerrar
    b.sock := s, b.fase := "conectando", b.rx := [], b.seq := 0, b.listo := false
    BudsEstado("Conectando…")
    SetTimer(BudsTiempoAgotado, -15000)
    if (DllCall("ws2_32\connect", "Ptr", s, "Ptr", addr, "Int", 30, "Int") = 0) {
        BudsAlConectar()
        return
    }
    err := DllCall("ws2_32\WSAGetLastError", "Int")
    if (err != 10035)                     ; 10035 = sigue conectando en segundo plano
        BudsCerrar("No se pudo conectar (" err ")", err != 10048)
}

BudsTiempoAgotado() {
    if (IsObject(gBuds) && gBuds.fase != "" && !gBuds.listo)
        BudsCerrar("Los audífonos no respondieron", true)
}

BudsAlSocket(wParam, lParam, *) {
    b := gBuds
    if !(IsObject(b) && b.sock && wParam = b.sock)
        return
    evento := lParam & 0xFFFF, err := (lParam >> 16) & 0xFFFF
    if (evento = 0x10) {                  ; FD_CONNECT
        if err                            ; 10048 = otro programa los tiene ocupados (no cuenta como fallo)
            SetTimer(BudsCerrar.Bind(err = 10061 || err = 10060 ? "Desconectados" : "No se pudo conectar (" err ")", err != 10048), -1)
        else
            SetTimer(BudsAlConectar, -1)
    } else if (evento = 0x01)             ; FD_READ
        SetTimer(BudsLeer, -1)
    else if (evento = 0x20)               ; FD_CLOSE
        SetTimer(BudsAlCerrarse, -1)
    return 0
}

BudsAlCerrarse() {
    BudsLeer()
    BudsCerrar("Desconectados")
}

BudsAlConectar() {
    b := gBuds
    if !(IsObject(b) && b.sock && b.fase = "conectando")
        return
    b.fase := "autenticando"
    reto := [0x01]
    loop 16
        reto.Push(Random(0, 255))
    BudsEnviar(0xC4, 0x50, reto)
}

BudsCerrarSocket() {
    if !(IsObject(gBuds) && gBuds.sock)
        return
    s := gBuds.sock, gBuds.sock := 0
    DllCall("ws2_32\WSAAsyncSelect", "Ptr", s, "Ptr", A_ScriptHwnd, "UInt", 0, "Int", 0)
    DllCall("ws2_32\closesocket", "Ptr", s)
}

; fallo = true si no respondieron al control: después de 3 intentos se asume que
; ese modelo no lo tiene (por ejemplo unos Redmi Buds 3 Lite) y se deja de intentar
BudsCerrar(motivo := "Desconectados", fallo := false) {
    b := gBuds
    if !IsObject(b)
        return
    SetTimer(BudsTiempoAgotado, 0)
    if (fallo && b.hex != "" && !b.listo) {
        b.fallos[b.hex] := (b.fallos.Has(b.hex) ? b.fallos[b.hex] : 0) + 1
        if (b.fallos[b.hex] >= 3 && !b.sinControl.Has(b.hex)) {
            b.sinControl[b.hex] := true
            Registrar(b.nombre ": no respondió al control de Xiaomi; se muestra solo la batería de Windows", "INFO")
        }
    }
    BudsCerrarSocket()
    b.fase := "", b.listo := false, b.rx := [], b.sonando := false
    BudsReiniciarDatos()
    if b.cola.Length {
        b.cola := []
        OSD("No pude conectar con los audífonos", , "FBBF24", Chr(0xE7F6))
    }
    BudsEstado(motivo)
}

BudsEstado(txt) {
    gBuds.estadoTxt := txt
    BudsAlCambiar()
}

; =====================================================================
;  MENSAJES
; =====================================================================
BudsEnviar(tipo, op, datos := [], seq := "") {
    b := gBuds
    if !(IsObject(b) && b.sock)
        return false
    if (seq = "")
        seq := b.seq, b.seq := (b.seq + 1) & 0xFF
    pedido := tipo & 0x40
    largo := datos.Length + (pedido ? 1 : 2)
    bytes := [0xFE, 0xDC, 0xBA, tipo, op, (largo >> 8) & 0xFF, largo & 0xFF]
    if !pedido
        bytes.Push(0x00)
    bytes.Push(seq & 0xFF)
    for v in datos
        bytes.Push(v & 0xFF)
    bytes.Push(0xEF)
    buf := Buffer(bytes.Length)
    for i, v in bytes
        NumPut("UChar", v, buf, i - 1)
    return DllCall("ws2_32\send", "Ptr", b.sock, "Ptr", buf, "Int", buf.Size, "Int", 0, "Int") = buf.Size
}

BudsLeer() {
    b := gBuds
    if !(IsObject(b) && b.sock)
        return
    buf := Buffer(1024)
    loop {
        n := DllCall("ws2_32\recv", "Ptr", b.sock, "Ptr", buf, "Int", buf.Size, "Int", 0, "Int")
        if (n <= 0)
            break
        loop n
            b.rx.Push(NumGet(buf, A_Index - 1, "UChar"))
    }
    for m in BudsSeparar(b.rx)
        BudsManejar(m)
}

; Saca de rx los mensajes completos; lo que sobra se queda para la siguiente lectura
BudsSeparar(rx) {
    msgs := []
    loop {
        ini := 0
        loop Max(0, rx.Length - 2)
            if (rx[A_Index] = 0xFE && rx[A_Index + 1] = 0xDC && rx[A_Index + 2] = 0xBA) {
                ini := A_Index
                break
            }
        if !ini {
            if (rx.Length > 2)
                rx.RemoveAt(1, rx.Length - 2)
            return msgs
        }
        if (ini > 1)
            rx.RemoveAt(1, ini - 1)
        if (rx.Length < 8)
            return msgs
        total := ((rx[6] << 8) | rx[7]) + 8
        if (rx.Length < total)
            return msgs
        tipo := rx[4]
        p := (tipo & 0x40) ? 9 : 10       ; donde empiezan los datos (las respuestas traen un byte de estado)
        datos := []
        loop Max(0, total - p)
            datos.Push(rx[p + A_Index - 1])
        msgs.Push({tipo: tipo, op: rx[5], seq: rx[p - 1], datos: datos})
        rx.RemoveAt(1, total)
    }
}

; Recorre bloques [largo, indice, datos...] y devuelve [{idx, b}] (b = el bloque con su largo)
BudsTlv(d, desfase := 1) {
    out := [], i := 1
    while (i < d.Length) {
        largo := d[i]
        if (!largo || i + desfase > d.Length)
            break
        bloque := []
        loop Min(largo + 1, d.Length - i + 1)
            bloque.Push(d[i + A_Index - 1])
        out.Push({idx: d[i + desfase], b: bloque})
        i += largo + 1
    }
    return out
}

BudsManejar(m) {
    b := gBuds, d := m.datos
    switch m.op {
        case 0x50:                            ; desafio de autenticacion
            if (m.tipo = 0x04) {
                BudsEnviar(0xC4, 0x51, [0x01, 0x00])
            } else if (d.Length >= 17) {
                reto := []
                loop 16
                    reto.Push(d[A_Index + 1])
                resp := BudsSaferRespuesta(reto)
                resp.InsertAt(1, 0x01)
                BudsEnviar(0x04, 0x50, resp, m.seq)
            }
            return
        case 0x51:                            ; los audifonos confirman: ya podemos pedir datos
            if (m.tipo = 0x04)
                return
            BudsEnviar(0x04, 0x51, [0x01], m.seq)
            BudsEnviar(0xC4, 0x02, [0xFF, 0xFF, 0xFF, 0xFF])
            BudsEnviar(0xC4, 0x09, [0xFF, 0xFF, 0xFF, 0xFF])
            BudsEnviar(0xC4, 0xF3, [0x00, 0x0B])
            BudsEnviar(0xC4, 0xF3, [0x00, 0x07])
            return
        case 0x02:                            ; info del dispositivo
            for t in BudsTlv(d) {
                if (t.idx = 0x01 && t.b.Length >= 4) {
                    fw := ""
                    for v in [t.b[3], t.b[4]]
                        fw .= (fw = "" ? "" : ".") (v >> 4) "." (v & 0xF)
                    b.fw := fw
                } else if (t.idx = 0x07 && t.b.Length >= 5)
                    BudsBaterias(t.b)
            }
            if !b.listo
                BudsListo()
        case 0x09:                            ; info de uso
            for t in BudsTlv(d)
                if (t.idx = 0x09 && t.b.Length >= 3)
                    b.modo := t.b[3]
        case 0x0E:                            ; estado: bateria y modo
            for t in BudsTlv(d) {
                if (t.idx = 0x00 && t.b.Length >= 5)
                    BudsBaterias(t.b)
                else if (t.idx = 0x04 && t.b.Length >= 3)
                    b.modo := t.b[3]
            }
            BudsEnviar(0x04, 0x0E, [], m.seq)
        case 0xF3:                            ; respuesta a "leer ajuste"
            if (d.Length < 4)
                return
            if (d[3] = 0x07)
                b.eq := d[4]
            else if (d[3] = 0x0B && d.Length >= 5)
                BudsNivel(d[4], d[5], false)
        case 0xF4:                            ; aviso: cambiaron un ajuste desde los audifonos
            for t in BudsTlv(d, 2)
                if (t.idx = 0x0B && t.b.Length >= 5)
                    BudsNivel(t.b[4], t.b[5], true)
            BudsEnviar(0x04, 0xF4, [], m.seq)
        default:
            return
    }
    BudsAlCambiar()
}

BudsBaterias(bl) {
    gBuds.izq := BudsBat(bl[3]), gBuds.der := BudsBat(bl[4]), gBuds.estuche := BudsBat(bl[5])
}

BudsNivel(modo, nivel, cambiaModo) {
    if cambiaModo
        gBuds.modo := modo
    if (modo = 1)
        gBuds.anc := nivel
    else if (modo = 2)
        gBuds.trans := nivel
}

BudsListo() {
    b := gBuds
    SetTimer(BudsTiempoAgotado, 0)
    b.listo := true, b.fase := "listo", b.estadoTxt := ""
    if b.fallos.Has(b.hex)
        b.fallos.Delete(b.hex)
    Registrar("Redmi Buds conectados: " b.nombre (b.fw != "" ? "  (firmware " b.fw ")" : ""), "INFO")
    if b.cola.Length
        SetTimer(BudsEjecutarCola, -400)     ; espera a que lleguen el modo y el ecualizador
}

BudsEjecutarCola() {
    if !(IsObject(gBuds) && gBuds.listo)
        return
    cola := gBuds.cola, gBuds.cola := []
    for fn in cola
        try fn.Call()
}

; =====================================================================
;  AUTENTICACION: SAFER+ de Bluetooth (clave de 128 bits, 8 rondas)
;  con los cambios que usa Xiaomi
; =====================================================================
BudsSaferRespuesta(reto) {
    static POT45 := 0, LOG45 := 0, BIAS := 0
    static SEC := [0x11, 0x22, 0x33, 0x33, 0x22, 0x11, 0x11, 0x22, 0x33, 0x33, 0x22, 0x11, 0x11, 0x22, 0x33, 0x33]
    static COEF := [
        [2, 1, 1, 1, 4, 2, 1, 1, 2, 2, 4, 2, 4, 4, 16, 8],
        [2, 1, 1, 1, 4, 2, 1, 1, 1, 1, 2, 1, 2, 2, 8, 4],
        [1, 1, 4, 2, 2, 2, 4, 2, 16, 8, 4, 4, 2, 1, 1, 1],
        [1, 1, 4, 2, 1, 1, 2, 1, 8, 4, 2, 2, 2, 1, 1, 1],
        [16, 8, 2, 2, 4, 2, 4, 4, 1, 1, 4, 2, 1, 1, 2, 1],
        [8, 4, 1, 1, 2, 1, 2, 2, 1, 1, 4, 2, 1, 1, 2, 1],
        [2, 2, 4, 2, 4, 4, 16, 8, 2, 1, 1, 1, 4, 2, 1, 1],
        [1, 1, 2, 1, 2, 2, 8, 4, 2, 1, 1, 1, 4, 2, 1, 1],
        [4, 2, 4, 4, 16, 8, 2, 2, 1, 1, 2, 1, 1, 1, 4, 2],
        [2, 1, 2, 2, 8, 4, 1, 1, 1, 1, 2, 1, 1, 1, 4, 2],
        [4, 4, 16, 8, 1, 1, 2, 1, 4, 2, 1, 1, 4, 2, 2, 2],
        [2, 2, 8, 4, 1, 1, 2, 1, 4, 2, 1, 1, 2, 1, 1, 1],
        [1, 1, 2, 1, 1, 1, 4, 2, 4, 4, 16, 8, 2, 2, 4, 2],
        [1, 1, 2, 1, 1, 1, 4, 2, 2, 2, 8, 4, 1, 1, 2, 1],
        [4, 2, 1, 1, 2, 1, 1, 1, 4, 2, 2, 2, 16, 8, 4, 4],
        [4, 2, 1, 1, 2, 1, 1, 1, 2, 1, 1, 1, 8, 4, 2, 2]
    ]
    if !POT45 {
        ; POT45[i+1] = 45^i mod 257 (256 se guarda como 0); LOG45 es la inversa
        POT45 := [], LOG45 := []
        loop 256
            POT45.Push(0), LOG45.Push(0)
        v := 1
        loop 256 {
            i := A_Index - 1
            POT45[i + 1] := (v = 256) ? 0 : v
            if (i >= 1 && v != 256)
                LOG45[v + 1] := i
            v := Mod(v * 45, 257)
        }
        LOG45[1] := 128
        BIAS := []
        loop 16 {
            i := A_Index - 1, fila := []
            loop 16 {
                j := A_Index - 1
                r := BudsPotencia(45, BudsPotencia(45, 17 * (i + 2) + (j + 1)))
                fila.Push(r = 256 ? 0 : r)
            }
            BIAS.Push(fila)
        }
    }
    ; --- claves de cada ronda ---
    clave := reto.Clone()
    clave[16] ^= 6
    claves := [clave.Clone()]
    reg := clave.Clone(), x := 0
    for v in clave
        x ^= v
    reg.Push(x)
    loop 16 {
        n := A_Index
        loop 17
            reg[A_Index] := ((reg[A_Index] >> 5) | (reg[A_Index] << 3)) & 0xFF
        sub := []
        loop 16
            sub.Push((reg[Mod(n + A_Index - 1, 17) + 1] + BIAS[n][A_Index]) & 0xFF)
        claves.Push(sub)
    }
    ; --- 8 rondas ---
    c := SEC.Clone()
    loop 8 {
        r := A_Index - 1
        k1 := claves[2 * r + 1], k2 := claves[2 * r + 2]
        nuevo := []
        loop 16 {
            i := A_Index - 1, bit := (1 << i) & 0x9999
            v := c[A_Index]
            if (r = 2)
                v := bit ? v ^ SEC[A_Index] : (v + SEC[A_Index]) & 0xFF
            v := bit ? v ^ k1[A_Index] : (v + k1[A_Index]) & 0xFF
            v := bit ? POT45[v + 1] : LOG45[v + 1]
            ; aqui el patron se invierte: suma donde antes era XOR y viceversa
            v := bit ? (k2[A_Index] + v) & 0xFF : k2[A_Index] ^ v
            nuevo.Push(v)
        }
        c := []
        loop 16 {
            fila := COEF[A_Index], s := 0
            loop 16
                s += fila[A_Index] * nuevo[A_Index]
            c.Push(s & 0xFF)
        }
    }
    out := [], kf := claves[17]
    loop 16 {
        bit := (1 << (A_Index - 1)) & 0x9999
        out.Push(bit ? c[A_Index] ^ kf[A_Index] : (c[A_Index] + kf[A_Index]) & 0xFF)
    }
    return out
}

BudsPotencia(base, exp, m := 257) {
    r := 1
    loop exp
        r := Mod(r * base, m)
    return r
}

; =====================================================================
;  COMANDOS (tecla "Audífonos Bluetooth" con una opción de Redmi Buds)
; =====================================================================
BudsAccion(a) {
    op := Trim(a.p1)
    if (op = "")
        op := "Rotar modo de ruido"
    BudsIniciar()
    if gBuds.listo {
        BudsHacer(op)
        return
    }
    gBuds.cola := [BudsHacer.Bind(op)]      ; se hace apenas se conecten
    if (gBuds.fase = "")
        BudsConectar(true, Trim(a.p2))
    if (gBuds.fase = "") {                  ; ni siquiera empezo a conectar
        gBuds.cola := []
        OSD("Audífonos: " gBuds.estadoTxt, , "FBBF24", Chr(0xE7F6))
    } else
        OSD("Conectando con " gBuds.nombre "…", , "60A5FA", Chr(0xE7F6))
}

BudsHacer(op) {
    b := gBuds
    if RegExMatch(op, "^Cancelación: (\w+)", &m) {
        BudsPonerNivel(1, Map("ligera", 1, "equilibrada", 0, "profunda", 2, "adaptativa", 3)[m[1]])
        return
    }
    if RegExMatch(op, "^Transparencia: (\w+)", &m) {
        BudsPonerNivel(2, Map("normal", 0, "voz", 1, "ambiente", 2)[m[1]])
        return
    }
    if RegExMatch(op, "^Ecualizador: (\S+)", &m) {
        BudsPonerEq(Map("estándar", 0x00, "graves", 0x05, "agudos", 0x06, "voz", 0x01)[m[1]])
        return
    }
    switch op {
        case "Rotar modo de ruido":
            BudsPonerModo(b.modo = 1 ? 2 : b.modo = 2 ? 0 : 1)
        case "Cancelación de ruido / transparencia":
            BudsPonerModo(b.modo = 1 ? 2 : 1)
        case "Cancelación de ruido":
            BudsPonerModo(1)
        case "Transparencia":
            BudsPonerModo(2)
        case "Apagar (sin cancelación)":
            BudsPonerModo(0)
        case "Rotar nivel de cancelación":
            BudsPonerNivel(1, b.anc = 1 ? 0 : b.anc = 0 ? 2 : 1)       ; ligera → equilibrada → profunda
        case "Rotar ecualizador":
            orden := [0x00, 0x05, 0x06, 0x01], sig := orden[1]
            for i, v in orden
                if (v = b.eq)
                    sig := orden[Mod(i, orden.Length) + 1]
            BudsPonerEq(sig)
        case "Hacer sonar (buscar audífonos)":
            b.sonando := !b.sonando
            BudsEnviar(0xC4, 0xF2, [0x04, 0x00, 0x09, b.sonando ? 1 : 0, 0x03])
            OSD(b.sonando ? "Audífonos sonando  ·  otra vez para parar" : "Audífonos en silencio", , b.sonando ? "F472B6" : "8B8B93", Chr(0xE7F6))
        default:
            OSD("Acción de audífonos desconocida: " op, , "FBBF24", Chr(0xE7F6))
    }
}

BudsPonerModo(m) {
    BudsEnviar(0xC4, 0x08, [0x02, 0x04, m])
    gBuds.modo := m
    BudsAlCambiar()
    niv := BudsNombreNivel(m, m = 1 ? gBuds.anc : gBuds.trans)
    OSD(BudsNombreModo(m) (niv != "" ? "  ·  " niv : ""), , BudsColorModo(m), Chr(0xE7F6))
}

BudsPonerNivel(modo, nivel) {
    if (gBuds.modo != modo)
        BudsEnviar(0xC4, 0x08, [0x02, 0x04, modo])
    BudsEnviar(0xC4, 0xF2, [0x04, 0x00, 0x0B, modo, nivel])
    gBuds.modo := modo
    BudsNivel(modo, nivel, true)
    BudsAlCambiar()
    OSD(BudsNombreModo(modo) "  ·  " BudsNombreNivel(modo, nivel), , BudsColorModo(modo), Chr(0xE7F6))
}

BudsPonerEq(p) {
    BudsEnviar(0xC4, 0xF2, [0x03, 0x00, 0x07, p])
    gBuds.eq := p
    BudsAlCambiar()
    OSD("Ecualizador  ·  " BudsNombreEq(p), , "A78BFA", Chr(0xE7F6))
}

BudsTxtBat(x) => (x.nivel = "") ? "—" : x.nivel "%"

BudsMenorNivel() {
    menor := ""
    for x in [gBuds.izq, gBuds.der]
        if (x.nivel != "" && (menor = "" || x.nivel < menor))
            menor := x.nivel
    return menor
}

BudsColorModo(m) => (m = 1) ? "60A5FA" : (m = 2) ? "34D399" : "8B8B93"

; Activo = el control de Xiaomi esta conectado a ese dispositivo
BudsActivoEn(hex) => IsObject(gBuds) && gBuds.listo && gBuds.hex = hex

; Cada cambio redibuja el widget y revisa la bateria baja
BudsAlCambiar() {
    if gWidgets.Has("buds")
        BtRedibujar()
    b := gBuds
    if !(b.listo && gBateria)
        return
    menor := 101
    for x in [b.izq, b.der]
        if (x.nivel != "" && !x.carga)
            menor := Min(menor, x.nivel)
    if (menor <= 10 && b.avisoBat < 1) {
        b.avisoBat := 1
        OSD(b.nombre "  ·  batería baja", menor, "F87171", Chr(0xE7F6), 4500, true)
    } else if (menor > 20)
        b.avisoBat := 0
}
