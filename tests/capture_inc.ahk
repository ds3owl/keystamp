; 시험용. /include 로 본 스크립트 앞에 끼운다.
; 설정 창을 보이지 않게 만들어 두고, '키 고르기'가 창이 앞에 있는 것으로 알게 한다. 그래서 창을 띄우거나 포커스를 가져가지 않고 키 고르기를 시험할 수 있다.
; 써 넣으려는 것은 실제로 보내지 않고 파일에 적는다.
T_Out := EnvGet("QI_TEST_OUT")
A_IconHidden := true
; '키 고르기'는 기다리는 동안 모든 키를 받아 가서 삼킨다. 시험에서는 시험 자리의 키만 받아 가고 나머지는 그대로 지나가게 한다.
; 그래서 쓰는 사람이 타자를 치는 중에 돌려도 그 키를 삼키지 않고, 그 키 때문에 시험이 흔들리지도 않는다.
T_RealOpt := InputHook.Prototype.GetOwnPropDesc("KeyOpt").Call
T_RealStart := InputHook.Prototype.GetOwnPropDesc("Start").Call
InputHook.Prototype.DefineProp("KeyOpt", {Call: T_KeyOpt})
InputHook.Prototype.DefineProp("Start", {Call: T_Start})
; 시험 키를 보내려는 것은 적기만 한다. 그 밖의 것은 쓰는 사람이 실제로 누른 키를 본 스크립트가 다시 보내 주는 것이므로,
; 실제로 보내서 쓰는 사람의 타자가 빠지지 않게 한다 (무슨 키인지는 적지 않는다).
Send(keys) => keys ~= "i)sc0?76|sc0?6[c-e]|vk9[7-9]|vkd8|vke8" ? T_Log("Send|" keys) : (T_Log("User"), SendEvent(keys))
SendText(text) => T_Log("SendText|" text)
WinActive(*) => 1
OnError T_Error
SetTimer () => (BuildEntry(), T_Log("Built|" Entry.Hwnd)), -700

; 기록 파일에 한 줄 적는다. 시험이 그 파일을 읽는 순간과 겹쳐도 써지게 공유 모드로 열고, 그래도 안 되면 잠깐 뒤에 다시 한다.
; 어떤 경우에도 오류를 내지 않는다. 여기서 오류가 나면 AutoHotkey 의 오류 창이 쓰는 사람의 화면에 뜬다.
T_Log(line) {
    loop 100 {
        try {
            f := FileOpen(T_Out, "a", "UTF-8-RAW")
            f.Write(line "`n")
            f.Close()
            return
        }
        Sleep 15
    }
}

T_Error(err, mode) {
    try T_Log("ERROR|" err.Message "|" err.What "|" err.Line)
    return 1
}

T_Mine(sc) => sc = 0x76 || (sc >= 0x6C && sc <= 0x6E)    ; 시험에 쓰는 자리 넷

; '키 고르기'가 모든 키를 받아 가서 삼키겠다고 할 때만 바꾼다: 모든 키를 알려 받되, 삼키는 것은 시험 자리의 키만.
T_KeyOpt(h, keys, opts) {
    if !(keys = "{All}" && opts = "NS")
        return T_RealOpt(h, keys, opts)
    h.T_Pick := true
    h.VisibleText := true, h.VisibleNonText := true
    T_RealOpt(h, "{All}", "N")
    T_RealOpt(h, "{sc076}{sc06C}{sc06D}{sc06E}", "NS")
}

; '키 고르기'에는 시험 자리의 키만 넘긴다. 쓰는 사람이 누른 키는 넘기지 않는다 (무슨 키인지 보지도 적지도 않는다).
T_Start(h) {
    if h.HasOwnProp("T_Pick") {
        down := h.OnKeyDown, up := h.OnKeyUp
        h.OnKeyDown := (hook, vk, sc) => T_Mine(sc) && down(hook, vk, sc)
        h.OnKeyUp := (hook, vk, sc) => T_Mine(sc) && up(hook, vk, sc)
    }
    T_RealStart(h)
}
