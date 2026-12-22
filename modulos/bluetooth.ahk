; =====================================================================
;  DeckLibre  ·  bluetooth.ahk
;  Audífonos y parlantes de cualquier marca:
;   - Bluetooth (de diadema, de botón, parlantes): batería que reporta
;     Windows y conectar / desconectar con una tecla.
;   - USB, con receptor inalámbrico o con cable: volumen y si están en uso
;     (la batería de los receptores no la da Windows: cada marca la maneja
;     con su propio programa).
;  Todos se pueden poner como salida de audio con una tecla, y salen en el
;  widget "Audífonos".
;  Los Redmi / Xiaomi Buds además tienen cancelación de ruido,
;  ecualizador y batería de cada lado (buds.ahk).
; =====================================================================

BtOpciones() {
    lista := ["Conectar / desconectar", "Conectar", "Desconectar", "Usar como salida de audio", "Ver batería"]
    for op in BudsOpciones()
        lista.Push(op)
    return lista
}

BtIcono(d) => Chr(d.tipo = "parlante" ? 0xE7F5 : d.tipo = "teclado" ? 0xE765 : d.tipo = "control" ? 0xE7FC : 0xE7F6)

BtEnUso(d) => (d.tipo = "usb") ? d.enUso : (IsObject(gBt) && gBt.salida != "" && InStr(gBt.salida, d.nombre) > 0)

BtColorBat(n) => (n > 40) ? 0xFF4ADE80 : (n > 20) ? 0xFFFBBF24 : 0xFFF87171

; =====================================================================
;  DISPOSITIVOS
; =====================================================================
; Dispositivos de audio emparejados: [{nombre, addr, hex, conectado, tipo}]
BtListaAudio() {
    static lib := DllCall("LoadLibrary", "Str", "BluetoothApis", "Ptr")
    out := []
    if !lib
        return out
    p := Buffer(A_PtrSize = 8 ? 40 : 32, 0)          ; BLUETOOTH_DEVICE_SEARCH_PARAMS
    NumPut("UInt", p.Size, p, 0)
    NumPut("Int", 1, p, 4), NumPut("Int", 1, p, 8), NumPut("Int", 1, p, 16)   ; emparejados, recordados y conectados (sin buscar nuevos)
    info := Buffer(560, 0)                            ; BLUETOOTH_DEVICE_INFO
    NumPut("UInt", 560, info, 0)
    h := DllCall("BluetoothApis\BluetoothFindFirstDevice", "Ptr", p, "Ptr", info, "Ptr")
    if !h
        return out
    loop {
        cod := NumGet(info, 16, "UInt")
        if (((cod >> 8) & 0x1F) = 4) {                ; clase mayor 4 = audio
            menor := (cod >> 2) & 0x3F                ; 5 parlante, 7 audio portátil, 8 carro, 10 equipo de sonido
            addr := NumGet(info, 8, "Int64")
            out.Push({nombre: StrGet(info.Ptr + 64, 248, "UTF-16"), addr: addr, hex: Format("{:012X}", addr)
                , conectado: NumGet(info, 20, "Int") != 0
                , tipo: (menor = 5 || menor = 7 || menor = 8 || menor = 10) ? "parlante" : "audifonos"})
        }
        if !DllCall("BluetoothApis\BluetoothFindNextDevice", "Ptr", h, "Ptr", info)
            break
    }
    DllCall("BluetoothApis\BluetoothFindDeviceClose", "Ptr", h)
    return out
}

BtNombresAudio() {
    nombres := [], vistos := Map()
    for fuente in [BtListaAudio, UsbListaAudio] {
        try {
            for d in fuente()
                if !vistos.Has(d.nombre)
                    vistos[d.nombre] := true, nombres.Push(d.nombre)
        }
    }
    return nombres
}

; ---------------- USB (con receptor o con cable) ----------------
; Salidas de audio activas que van por USB: [{nombre, id, hex, conectado, tipo, vol, mute, enUso}]
UsbListaAudio() {
    static PK_ENUM := ClavePropiedad("{A45C254E-DF1C-4EFD-8020-67D146A850E0}", 24)   ; PKEY_Device_EnumeratorName
    static PK_IFAZ := ClavePropiedad("{026E516E-B814-414B-83CD-856D6FEF4822}", 2)    ; PKEY_DeviceInterface_FriendlyName
    static IID_AEV := GuidBuf("{5CDF2C82-841E-4546-9722-0CF74078229A}")              ; IAudioEndpointVolume
    out := [], actual := "", col := 0, n := 0
    try actual := SalidaActual()
    ComCall(3, EnumeradorAudio(), "Int", 0, "UInt", 1, "Ptr*", &col)                 ; salidas activas
    col := ComValue(13, col)
    ComCall(3, col, "UInt*", &n)
    loop n {
        try {
            dev := 0, ps := 0, aev := 0, vol := 0.0, mute := 0
            ComCall(4, col, "UInt", A_Index - 1, "Ptr*", &dev)
            dev := ComValue(13, dev)
            ComCall(4, dev, "UInt", 0, "Ptr*", &ps)
            ps := ComValue(13, ps)
            if (LeerTextoProp(ps, PK_ENUM) != "USB")
                continue
            nombre := RegExReplace(LeerTextoProp(ps, PK_IFAZ), "^\d+- ")              ; Windows le pone "2- " si se repite
            if (nombre = "")
                nombre := NombreDispositivo(dev)
            id := IdDispositivo(dev)
            ComCall(3, dev, "Ptr", IID_AEV, "UInt", 23, "Ptr", 0, "Ptr*", &aev)
            aev := ComValue(13, aev)
            ComCall(9, aev, "Float*", &vol)                                       ; GetMasterVolumeLevelScalar
            ComCall(15, aev, "Int*", &mute)                                       ; GetMute
            out.Push({nombre: nombre, id: id, hex: "USB|" id, conectado: true, tipo: "usb"
                , vol: Round(vol * 100), mute: mute != 0, enUso: id = actual})
        }
    }
    return out
}

; ---------------- Receptores USB de 2.4 GHz (teclado, mouse, control) ----------------
; Los que vienen con su receptor: Windows solo dice que estan conectados; la
; bateria sale si el aparato la da en formato estandar (RecBaterias). Se
; reconocen por el nombre que reporta el receptor ("2.4G Wireless Receiver",
; "Controller"...). Los audifonos por
; receptor ya salen en UsbListaAudio.
UsbReceptores() {
    out := []
    for inst, nombre in UsbNombres() {
        if RegExMatch(nombre, "i)bluetooth|802\.11|wlan|wi-?fi|audio|headset")   ; el adaptador Bluetooth o de red, audifonos
            continue
        if RegExMatch(nombre, "i)controller|gamepad|joystick|xbox")
            t := "control"
        else if RegExMatch(nombre, "i)receiver|receptor|wireless|2\.4|dongle|unifying|lightspeed|nano")
            t := "teclado"
        else
            continue
        out.Push({nombre: nombre, hex: "REC|" inst, conectado: true, tipo: t})
    }
    return out
}

; Los aparatos USB conectados con el nombre que reportan: {"USB\VID_3554&PID_FA09\..." -> "2.4G Wireless Receiver"}
UsbNombres() {
    static lib := DllCall("LoadLibrary", "Str", "setupapi", "Ptr")
    static clave := ClavePropiedad("{540B947E-8B40-45BC-A8A2-6A0B894CBDA2}", 4)   ; DEVPKEY_Device_BusReportedDeviceDesc
    out := Map()
    set := DllCall("setupapi\SetupDiGetClassDevsW", "Ptr", 0, "WStr", "USB", "Ptr", 0, "UInt", 0x6, "Ptr")   ; presentes, todas las clases
    if (set = -1)
        return out
    tam := A_PtrSize = 8 ? 32 : 28
    dato := Buffer(tam, 0), id := Buffer(1024), val := Buffer(512, 0), i := 0
    loop {
        NumPut("UInt", tam, dato, 0)
        if !DllCall("setupapi\SetupDiEnumDeviceInfo", "Ptr", set, "UInt", i++, "Ptr", dato)
            break
        if !DllCall("setupapi\SetupDiGetDeviceInstanceIdW", "Ptr", set, "Ptr", dato, "Ptr", id, "UInt", 512, "Ptr", 0)
            continue
        inst := StrGet(id, "UTF-16"), tipo := 0
        if (InStr(inst, "&MI_") || InStr(inst, "&IG_"))   ; partes del mismo aparato
            continue
        if DllCall("setupapi\SetupDiGetDevicePropertyW", "Ptr", set, "Ptr", dato, "Ptr", clave, "UInt*", &tipo, "Ptr", val, "UInt", val.Size, "Ptr", 0, "UInt", 0)
            out[inst] := Trim(StrGet(val, "UTF-16"))
    }
    DllCall("setupapi\SetupDiDestroyDeviceInfoList", "Ptr", set)
    return out
}

; Nombre de un teclado para la gente: "HID\VID_048D&PID_C996&..." -> "Teclado de la laptop"
NombreTeclado(h) {
    if InStr(h, "ACPI\")
        return "Teclado integrado (PS/2)"
    if !RegExMatch(h, "i)VID_(\w{4})&PID_(\w{4})", &m)
        return h
    if (m[1] = "048D")                           ; ITE: el controlador del teclado de casi todas las laptops
        return "Teclado de la laptop"
    for inst, nombre in UsbNombres()
        if InStr(inst, "VID_" m[1] "&PID_" m[2])
            return nombre
    return "Teclado USB " m[1] ":" m[2]
}

; Lo que de verdad se sabe de un aparato con receptor (d.contesta sale de baterias.ahk):
;  - contesto la ultima vez que se le pregunto, o lo usaste hace poco: esta prendido
;  - no contesto: dormido o apagado (no se puede saber cual de los dos)
;  - de las marcas que no se conocen solo se sabe que el receptor esta puesto
RecEstado(d) {
    uso := RecUltimoUso(d), usado := (uso != "") ? "  ·  usado " TextoHace(uso) : ""
    if (d.contesta = true || (uso != "" && uso < 120000))
        return {txt: "Conectado" usado, vivo: true}
    if (d.contesta = false)                  ; la ultima bateria que dio, con su edad
        return {txt: "Dormido o apagado" (IsObject(d.bat) ? "  ·  " d.bat.t " " TextoHace(d.batHace) : ""), vivo: false}
    return {txt: "Receptor conectado" usado, vivo: false}
}

TextoHace(t) => t < 60000 ? "ahora" : t < 3600000 ? "hace " t // 60000 " min" : "hace " t // 3600000 " h"

; Milisegundos desde que lo usaste, o "" si no se sabe
RecUltimoUso(d) {
    static xi := DllCall("LoadLibrary", "Str", "xinput1_4", "Ptr"), paquetes := Map(), usos := Map()
    if (d.tipo = "teclado")                      ; el teclado principal ya se escucha para el modo automatico
        return (gPrincipalUso && RegExMatch(d.hex, "i)VID_\w{4}&PID_\w{4}", &m) && InStr(gPrincipalHandle, m[0])) ? A_TickCount - gPrincipalUso : ""
    mejor := ""                                  ; control: XInput cuenta cada cambio de botones y palancas
    loop 4 {
        st := Buffer(16, 0)
        if DllCall("xinput1_4\XInputGetState", "UInt", A_Index - 1, "Ptr", st, "UInt")
            continue
        p := NumGet(st, 0, "UInt")
        if (paquetes.Has(A_Index) && paquetes[A_Index] != p)
            usos[A_Index] := A_TickCount
        paquetes[A_Index] := p
        if usos.Has(A_Index)
            mejor := (mejor = "") ? A_TickCount - usos[A_Index] : Min(mejor, A_TickCount - usos[A_Index])
    }
    return mejor
}

ClavePropiedad(fmtid, pid) {
    k := Buffer(20, 0)
    DllCall("ole32\CLSIDFromString", "Str", fmtid, "Ptr", k)
    NumPut("UInt", pid, k, 16)
    return k
}

LeerTextoProp(ps, clave) {
    pv := Buffer(24, 0)
    ComCall(5, ps, "Ptr", clave, "Ptr", pv)                                       ; IPropertyStore::GetValue
    s := (NumGet(pv, 0, "UShort") = 31) ? StrGet(NumGet(pv, 8, "Ptr"), "UTF-16") : ""
    DllCall("ole32\PropVariantClear", "Ptr", pv)
    return s
}

; Pone esos audifonos como salida de audio de Windows. Si son Bluetooth y
; estan desconectados, primero los conecta.
BtUsarSalida(nombre, conectarSiHaceFalta := true) {
    if (nombre = "") {
        OSD("Elige qué audífonos en la acción de la tecla", , "FBBF24", Chr(0xE767))
        return
    }
    mejor := 0
    for s in ListaSalidas() {
        if !InStr(s.nombre, nombre)
            continue
        manos := RegExMatch(s.nombre, "i)Hands-Free|manos libres|con micr")       ; mejor la de musica (estereo)
        if (!mejor || (mejor.manos && !manos))
            mejor := {id: s.id, manos: manos}
    }
    if mejor {
        PonerSalida(mejor.id)
        OSD(nombre "  ·  salida de audio", , "22D3EE", Chr(0xE767))
        SetTimer(BtRefrescar, -1500)
        return
    }
    d := BtBuscar(nombre, BtListaAudio())
    if (conectarSiHaceFalta && d && !d.conectado) {
        BtConectarUno(d, true)
        SetTimer(BtUsarSalida.Bind(nombre, false), -6000)
        return
    }
    OSD("No encontré la salida de «" nombre "»", , "FBBF24", Chr(0xE767))
}

; Exacto, luego que empiece igual, luego que lo contenga
BtBuscar(nombre, lista) {
    for modo in [1, 2, 3]
        for d in lista
            if (modo = 1 ? d.nombre = nombre : modo = 2 ? InStr(d.nombre, nombre) = 1 : InStr(d.nombre, nombre))
                return d
    return 0
}

; Batería que reportan los audífonos a Windows (la misma de Configuración > Bluetooth).
; Está en el nodo "Hands-Free" de cada dispositivo. Devuelve Map(direccion, %)
BtBaterias() {
    static lib := DllCall("LoadLibrary", "Str", "setupapi", "Ptr")
    static clave := BtClaveBateria()
    out := Map()
    set := DllCall("setupapi\SetupDiGetClassDevsW", "Ptr", 0, "WStr", "BTHENUM", "Ptr", 0, "UInt", 0x6, "Ptr")   ; presentes, todas las clases
    if (set = -1)
        return out
    tam := A_PtrSize = 8 ? 32 : 28                    ; SP_DEVINFO_DATA
    dato := Buffer(tam, 0), id := Buffer(1024), val := Buffer(4, 0)
    i := 0
    loop {
        NumPut("UInt", tam, dato, 0)
        if !DllCall("setupapi\SetupDiEnumDeviceInfo", "Ptr", set, "UInt", i++, "Ptr", dato)
            break
        tipo := 0
        if !DllCall("setupapi\SetupDiGetDevicePropertyW", "Ptr", set, "Ptr", dato, "Ptr", clave, "UInt*", &tipo, "Ptr", val, "UInt", 4, "Ptr", 0, "UInt", 0)
            continue
        if !DllCall("setupapi\SetupDiGetDeviceInstanceIdW", "Ptr", set, "Ptr", dato, "Ptr", id, "UInt", 512, "Ptr", 0)
            continue
        if RegExMatch(StrGet(id, "UTF-16"), "i)&([0-9A-F]{12})_C", &m)
            out[StrUpper(m[1])] := NumGet(val, 0, "UChar")
    }
    DllCall("setupapi\SetupDiDestroyDeviceInfoList", "Ptr", set)
    return out
}

BtClaveBateria() {
    k := Buffer(20, 0)                                ; DEVPROPKEY de la bateria Bluetooth
    DllCall("ole32\CLSIDFromString", "Str", "{104EA319-6EE2-4701-BD47-8DDBF425BBE5}", "Ptr", k)
    NumPut("UInt", 2, k, 16)
    return k
}

; Conecta o desconecta como lo hace Windows: a través de las salidas de audio del
; dispositivo (KSPROPERTY_ONESHOT_RECONNECT / DISCONNECT del driver de audio Bluetooth).
; Devuelve en cuántas salidas funcionó.
BtConexion(hex, conectar) {
    static IID_TOPO := GuidBuf("{2A07407E-6497-4A18-9787-32F79BD0D98F}")   ; IDeviceTopology
    static IID_KS := GuidBuf("{28F54685-06FD-11D2-B27A-00A0C9223196}")     ; IKsControl
    prop := Buffer(24, 0)                             ; KSPROPERTY
    DllCall("ole32\CLSIDFromString", "Str", "{7FA06C40-B8F6-4C7E-8556-E8C33A12E54D}", "Ptr", prop)   ; KSPROPSETID_BtAudio
    NumPut("UInt", conectar ? 0 : 1, prop, 16)        ; 0 = reconectar, 1 = desconectar
    NumPut("UInt", 1, prop, 20)                       ; KSPROPERTY_TYPE_GET
    hechos := 0, col := 0, n := 0
    ComCall(3, EnumeradorAudio(), "Int", 2, "UInt", 0xF, "Ptr*", &col)     ; salidas y entradas, en cualquier estado
    col := ComValue(13, col)
    ComCall(3, col, "UInt*", &n)
    loop n {
        try {
            dev := 0, topo := 0, con := 0, pid := 0, otro := 0, ks := 0, ret := 0
            ComCall(4, col, "UInt", A_Index - 1, "Ptr*", &dev)
            dev := ComValue(13, dev)
            ComCall(3, dev, "Ptr", IID_TOPO, "UInt", 23, "Ptr", 0, "Ptr*", &topo)   ; Activate
            topo := ComValue(13, topo)
            ComCall(4, topo, "UInt", 0, "Ptr*", &con)                  ; GetConnector(0)
            con := ComValue(13, con)
            ComCall(10, con, "Ptr*", &pid)                             ; GetDeviceIdConnectedTo
            filtro := StrGet(pid, "UTF-16")
            DllCall("ole32\CoTaskMemFree", "Ptr", pid)
            if !BtFiltroEs(filtro, hex)
                continue
            ComCall(8, con, "Ptr*", &otro)                             ; GetConnectedTo
            otro := ComValue(13, otro)
            parte := ComObjQuery(otro, "{AE2DE0E4-5BCA-4F2D-AA46-5D13F8FDB3A9}")   ; IPart
            ComCall(13, parte, "UInt", 1, "Ptr", IID_KS, "Ptr*", &ks)  ; Activate(IKsControl)
            ks := ComValue(13, ks)
            ComCall(3, ks, "Ptr", prop, "UInt", 24, "Ptr", 0, "UInt", 0, "UInt*", &ret)   ; KsProperty
            hechos++
        }
    }
    return hechos
}

; El driver de musica (A2DP) lleva la direccion en su nombre; el de manos libres
; (bthhfenum) no, pero su "padre" en el Administrador de dispositivos si
BtFiltroEs(filtro, hex) {
    if InStr(filtro, hex)
        return true
    if !RegExMatch(filtro, "i)(bthhfenum#[^#]+#[^#]+)#", &m)
        return false
    dn := 0, padre := 0, buf := Buffer(1024, 0)
    if DllCall("cfgmgr32\CM_Locate_DevNodeW", "UInt*", &dn, "WStr", StrReplace(m[1], "#", "\"), "UInt", 1)   ; 1 = aunque no este presente
        return false
    if DllCall("cfgmgr32\CM_Get_Parent", "UInt*", &padre, "UInt", dn, "UInt", 0)
        return false
    if DllCall("cfgmgr32\CM_Get_Device_IDW", "UInt", padre, "Ptr", buf, "UInt", 512, "UInt", 0)
        return false
    return InStr(StrGet(buf, "UTF-16"), hex) > 0
}

; =====================================================================
;  ACCION DE TECLA "Audífonos Bluetooth"
; =====================================================================
BtAccion(a) {
    op := Trim(a.p1)
    switch op {
        case "Conectar / desconectar", "Conectar", "Desconectar":
            BtConectarAccion(op, Trim(a.p2))
        case "Usar como salida de audio":
            BtUsarSalida(Trim(a.p2))
        case "Ver batería":
            BtOsdBateria(Trim(a.p2))
        default:
            BudsAccion(a)                     ; cancelacion de ruido, ecualizador... (Redmi / Xiaomi)
    }
}

BtConectarAccion(op, nombre) {
    lista := BtListaAudio()
    if (nombre = "") {                        ; sin nombre: desconecta los que esten conectados
        conectados := []
        for d in lista
            if d.conectado
                conectados.Push(d)
        if (op != "Conectar" && conectados.Length) {
            for d in conectados
                BtConectarUno(d, false)
            return
        }
        OSD("Elige qué audífonos en la acción de la tecla", , "FBBF24", Chr(0xE7F6))
        return
    }
    d := BtBuscar(nombre, lista)
    if !d {
        usb := 0
        try usb := BtBuscar(nombre, UsbListaAudio())
        OSD(usb ? usb.nombre " va por USB: se conecta solo con su receptor" : "No encontré «" nombre "» en Bluetooth", , "FBBF24", Chr(0xE7F6))
        return
    }
    BtConectarUno(d, (op = "Conectar") ? true : (op = "Desconectar") ? false : !d.conectado)
}

BtConectarUno(d, conectar) {
    if (!conectar && IsObject(gBuds) && gBuds.hex = d.hex && gBuds.fase != "")
        BudsCerrar("Desconectados")           ; primero se suelta el control de Xiaomi
    n := 0
    try n := BtConexion(d.hex, conectar)
    if !n {
        OSD("Windows no deja " (conectar ? "conectar " : "desconectar ") d.nombre, , "FBBF24", BtIcono(d))
        return
    }
    OSD((conectar ? "Conectando " : "Desconectando ") d.nombre "…", , conectar ? "60A5FA" : "8B8B93", BtIcono(d))
    SetTimer(BtRefrescar, -5000)
}

; nombre vacio = todos los conectados
BtOsdBateria(nombre := "") {
    BtEscanear()
    partes := []
    for d in gBt.lista {
        if (!d.conectado || (nombre != "" && !InStr(d.nombre, nombre)))
            continue
        if BudsActivoEn(d.hex) {
            n := BudsMenorNivel()
            t := "I " BudsTxtBat(gBuds.izq) "  ·  D " BudsTxtBat(gBuds.der) (gBuds.estuche.nivel != "" ? "  ·  Estuche " gBuds.estuche.nivel "%" : "")
        } else {
            n := gBt.bat.Has(d.hex) ? gBt.bat[d.hex] : ""
            t := (n = "") ? "sin dato" : n "%"
        }
        partes.Push({d: d, n: n, t: t})
    }
    if !partes.Length {
        usb := 0
        if (nombre != "")
            for u in gBt.usb
                if InStr(u.nombre, nombre)
                    usb := u
        if usb
            OSD(usb.nombre " va por USB: Windows no sabe su batería", , "8B8B93", Chr(0xE7F6), 3000)
        else
            OSD(nombre = "" ? "Ningún audífono Bluetooth conectado" : nombre " no está conectado", , "8B8B93", Chr(0xE7F6))
        return
    }
    if (partes.Length = 1) {
        p := partes[1], color := (p.n = "") ? "8B8B93" : HexColor(BtColorBat(p.n))
        if BudsActivoEn(p.d.hex)
            OSD(p.t, , color, BtIcono(p.d), 3000)
        else
            OSD(p.d.nombre, p.n, color, BtIcono(p.d), 3000)
        return
    }
    texto := ""
    for p in partes
        texto .= (texto = "" ? "" : "  ·  ") p.d.nombre " " (BudsActivoEn(p.d.hex) ? BudsTxtBat({nivel: p.n}) : p.t)
    OSD(texto, , "60A5FA", Chr(0xE7F6), 4000)
}

; Aviso de bateria baja de cualquier audifono (los Redmi con control avisan en buds.ahk)
BtAvisoBateria() {
    static avisados := Map()
    if !gBateria
        return
    for d in gBt.lista {
        if (!d.conectado || BudsActivoEn(d.hex) || !gBt.bat.Has(d.hex))
            continue
        n := gBt.bat[d.hex]
        if (n <= 10 && !avisados.Has(d.hex)) {
            avisados[d.hex] := true
            OSD(d.nombre "  ·  batería baja", n, "F87171", BtIcono(d), 4500, true)
        } else if (n > 20 && avisados.Has(d.hex))
            avisados.Delete(d.hex)
    }
}

; Se llama cada minuto desde RevisarBateria (con el widget abierto ya lo hace BtTick)
BtRevisarBateria() {
    if !gWidgets.Has("buds")
        BtEscanear()
}

; =====================================================================
;  WIDGET "Audio Bluetooth"
; =====================================================================
BtEscanear() {
    global gBt
    gBt := {lista: BtListaAudio(), bat: Map(), usb: [], rec: [], salida: ""}
    try gBt.bat := BtBaterias()
    try gBt.usb := UsbListaAudio()
    try gBt.rec := UsbReceptores()
    try RecBaterias(gBt.rec)
    try {                                     ; nombre de la salida de audio que esta en uso
        actual := SalidaActual()
        for s in ListaSalidas()
            if (s.id = actual)
                gBt.salida := s.nombre
    }
    if IsObject(gBuds)
        BudsAutoConectar(gBt.lista)
    BtAvisoBateria()
}

BtTick() {
    if !gWidgets.Has("buds") {
        SetTimer(BtTick, 0)
        return
    }
    BtEscanear()
    BtRedibujar()
}

BtRefrescar() {
    if gWidgets.Has("buds")
        BtTick()
}

; Primero los conectados (Bluetooth y USB); los Redmi con control llevan su tarjeta grande
BtSecciones(w) {
    todos := InStr(w.extra, "Todos")
    con := [], des := []
    for d in gBt.lista {
        if d.conectado
            con.Push({d: d, buds: BudsActivoEn(d.hex), alto: BudsActivoEn(d.hex) ? 194 : 48})
        else if todos
            des.Push({d: d, buds: false, alto: 48})
    }
    for d in gBt.usb
        con.Push({d: d, buds: false, alto: 48})
    for d in gBt.rec                          ; teclado, mouse o control con receptor de 2.4 GHz
        con.Push({d: d, buds: false, alto: 48})
    for s in des
        con.Push(s)
    return con
}

BtRedibujar() {
    if !gWidgets.Has("buds")
        return
    w := gWidgets["buds"]
    if !IsObject(gBt)
        BtEscanear()
    secs := BtSecciones(w)
    alto := 38 + 8 + (secs.Length ? 0 : 34)
    for s in secs
        alto += s.alto
    if (!w.st || w.altoL != alto) {           ; cambio cuantos hay: la tarjeta cambia de tamano
        if w.st
            CerrarCapa(w.st), w.st := 0
        w.altoL := alto
        AbrirCapaWidget(w, 280, alto)
    }
    st := w.st, k := st.k, gfx := st.gfx, fo := Fuentes(k), pad := 16 * k
    FondoWidget(st)
    conectados := 0
    for s in secs
        conectados += s.d.conectado && s.d.tipo != "usb" && SubStr(s.d.hex, 1, 4) != "REC|"   ; solo los Bluetooth: de un receptor no se sabe si el aparato esta prendido
    DibujarTexto(gfx, Chr(0xE7F6), pad - 1 * k, 11 * k, 18 * k, 18 * k, fo.ico, conectados ? 0xFF60A5FA : 0xFF5B5B63, fo.izq)
    DibujarTexto(gfx, "Inalámbricos", pad + 22 * k, 11 * k, 150 * k, 18 * k, fo.tit, 0xFF8B8B93, fo.izq)
    if conectados
        DibujarTexto(gfx, conectados (conectados = 1 ? " conectado" : " conectados"), st.ancho - pad - 100 * k, 11 * k, 100 * k, 18 * k, fo.tit, 0xFF5B5B63, fo.der)
    y := 38 * k
    if !secs.Length
        DibujarTexto(gfx, gBt.lista.Length ? "Ningún audífono conectado" : "No hay audífonos conectados ni emparejados", pad, y, st.ancho - 2 * pad, 30 * k, fo.sub, 0xFF8B8B93, fo.cen)
    for i, s in secs {
        if (i > 1)
            LineaW(gfx, pad, y, st.ancho - pad, y, 0x14FFFFFF, 1)
        if s.buds
            BtSeccionBuds(st, s.d, y)
        else
            BtFila(st, s.d, y)
        y += s.alto * k
    }
    MostrarCapa(st)
}

; conBateria = deja espacio a la derecha para el % y la barrita
BtEncabezadoDispositivo(st, d, y, estado, colorEstado, conBateria := true) {
    k := st.k, gfx := st.gfx, fo := Fuentes(k), pad := 16 * k
    con := d.conectado
    CirculoW(gfx, pad, y + 8 * k, 32 * k, con ? 0x2E3B82F6 : 0x14FFFFFF)
    DibujarTexto(gfx, BtIcono(d), pad, y + 8 * k, 32 * k, 32 * k, fo.ico, con ? 0xFF60A5FA : 0xFF5B5B63, fo.cen)
    x := pad + 44 * k, ancho := st.ancho - x - pad - (conBateria ? 64 * k : 0)
    DibujarTexto(gfx, d.nombre, x, y + 7 * k, ancho, 20 * k, fo.item, con ? 0xFFF4F4F5 : 0xFF8B8B93, fo.izq)
    DibujarTexto(gfx, estado, x, y + 26 * k, ancho, 16 * k, fo.sub, colorEstado, fo.izq)
}

; Una fila: icono, nombre, estado y bateria (la que reporta Windows)
BtFila(st, d, y) {
    k := st.k, gfx := st.gfx, fo := Fuentes(k), pad := 16 * k
    if !d.conectado {
        BtEncabezadoDispositivo(st, d, y, "Desconectado", 0xFF5B5B63)
        return
    }
    if (d.tipo = "teclado" || d.tipo = "control") {   ; por receptor: solo lo que el aparato contesto (baterias.ahk)
        e := RecEstado(d), columna := e.vivo || d.contesta = ""   ; dormido: la ultima bateria va en el texto, con su edad
        BtEncabezadoDispositivo(st, d, y, e.txt, e.vivo ? 0xFF4ADE80 : 0xFF8B8B93, columna)
        if (e.vivo && IsObject(d.bat))
            BtBarraBat(st, y, d.bat.n, d.bat.t)
        else if columna
            DibujarTexto(gfx, "Sin dato", st.ancho - pad - 56 * k, y + 10 * k, 56 * k, 16 * k, fo.sub, 0xFF5B5B63, fo.der)
        return
    }
    uso := BtEnUso(d) ? "  ·  en uso" : ""
    bx := st.ancho - pad - 56 * k
    if (d.tipo = "usb") {                     ; audio por USB: Windows da el volumen, la bateria no
        BtEncabezadoDispositivo(st, d, y, (d.mute ? "Silenciado" : "Volumen " d.vol " %") uso, 0xFF4ADE80, false)
        return
    }
    abriendo := IsObject(gBuds) && gBuds.hex = d.hex && gBuds.fase != "" && !gBuds.listo
    BtEncabezadoDispositivo(st, d, y, abriendo ? "Conectando control…" : "Conectado" uso, 0xFF4ADE80)
    if gBt.bat.Has(d.hex)
        BtBarraBat(st, y, gBt.bat[d.hex], gBt.bat[d.hex] "%")
    else
        DibujarTexto(gfx, "—", bx, y + 6 * k, 56 * k, 20 * k, fo.chip, 0xFF5B5B63, fo.der)
}

; El % (o el nivel) y la barrita a la derecha de una fila
BtBarraBat(st, y, n, texto) {
    k := st.k, gfx := st.gfx, fo := Fuentes(k), bx := st.ancho - 16 * k - 56 * k
    DibujarTexto(gfx, texto, bx, y + 6 * k, 56 * k, 20 * k, fo.chip, 0xFFF4F4F5, fo.der)
    RedondeadoW(gfx, bx + 8 * k, y + 30 * k, 48 * k, 5 * k, 2.5 * k, 0x1FFFFFFF)
    RedondeadoW(gfx, bx + 8 * k, y + 30 * k, Max(5 * k, 48 * k * n / 100), 5 * k, 2.5 * k, BtColorBat(n))
}

; Redmi / Xiaomi Buds con control: bateria de cada lado y del estuche, y el modo de ruido
BtSeccionBuds(st, d, y0) {
    k := st.k, gfx := st.gfx, fo := Fuentes(k), b := gBuds
    pad := 16 * k, GRIS := 0xFF8B8B93, BLANCO := 0xFFF4F4F5, APAGADO := 0xFF5B5B63
    BtEncabezadoDispositivo(st, d, y0, "Conectados" (b.fw != "" ? "  ·  firmware " b.fw : ""), 0xFF4ADE80, false)

    ; Tres anillos: izquierdo, derecho y estuche
    col := (st.ancho - 2 * pad) / 3, dd := 54 * k, y := y0 + 52 * k, grosor := 5 * k
    for i, x in [b.izq, b.der, b.estuche] {
        cx := pad + col * (i - 0.5), rx := cx - dd / 2
        pe := Lapiz(0x1CFFFFFF, grosor)
        DllCall("gdiplus\GdipDrawArc", "Ptr", gfx, "Ptr", pe, "Float", rx, "Float", y, "Float", dd, "Float", dd, "Float", 0, "Float", 360)
        BorrarLapiz(pe)
        if (x.nivel != "") {
            pe := Lapiz(x.carga ? 0xFF22D3EE : BtColorBat(x.nivel), grosor)
            DllCall("gdiplus\GdipSetPenStartCap", "Ptr", pe, "Int", 2)
            DllCall("gdiplus\GdipSetPenEndCap", "Ptr", pe, "Int", 2)
            DllCall("gdiplus\GdipDrawArc", "Ptr", gfx, "Ptr", pe, "Float", rx, "Float", y, "Float", dd, "Float", dd, "Float", -90, "Float", Max(1, 3.6 * x.nivel))
            BorrarLapiz(pe)
            DibujarTexto(gfx, x.nivel "%", rx, y, dd, dd, fo.chip, BLANCO, fo.cen)
            if x.carga
                DibujarTexto(gfx, Chr(0xE945), rx + dd - 8 * k, y - 6 * k, 16 * k, 16 * k, fo.ico, 0xFFFBBF24, fo.cen)
        } else
            DibujarTexto(gfx, "—", rx, y, dd, dd, fo.chip, APAGADO, fo.cen)
        DibujarTexto(gfx, ["Izquierdo", "Derecho", "Estuche"][i], cx - col / 2, y + dd + 6 * k, col, 16 * k, fo.sub, GRIS, fo.cen)
    }

    ; Modo de ruido como un selector de tres partes
    y := y0 + 136 * k, alto := 26 * k, ancho := st.ancho - 2 * pad, seg := ancho / 3
    RedondeadoW(gfx, pad, y, ancho, alto, alto / 2, 0x14FFFFFF)
    for i, nom in ["Apagado", "Cancelación", "Transparencia"] {
        m := i - 1, activo := b.modo = m
        if activo
            RedondeadoW(gfx, pad + seg * m + 2 * k, y + 2 * k, seg - 4 * k, alto - 4 * k, (alto - 4 * k) / 2, 0xFF000000 | Integer("0x" BudsColorModo(m)))
        DibujarTexto(gfx, nom, pad + seg * m, y, seg, alto, fo.sub, activo ? 0xFF0B0B0D : GRIS, fo.cen)
    }

    ; Pie: nivel y ecualizador
    y := y0 + 170 * k
    niv := BudsNombreNivel(b.modo, b.modo = 1 ? b.anc : b.trans), eq := BudsNombreEq(b.eq)
    DibujarTexto(gfx, niv != "" ? "Nivel  " niv : BudsNombreModo(b.modo), pad, y, ancho / 2, 16 * k, fo.sub, 0xFFA1A1AA, fo.izq)
    DibujarTexto(gfx, eq != "" ? "Ecualizador  " eq : "", pad + ancho / 2, y, ancho / 2, 16 * k, fo.sub, 0xFFA1A1AA, fo.der)
}
