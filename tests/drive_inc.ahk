; 시험용. /include 로 본 스크립트 앞에 끼운다.
; 본 스크립트가 써 넣으려는 것을 실제로 보내지 않고 파일에 적는다. 그래서 시험 중에 어느 창에도 글이 써지지 않는다.
; 시험 키는 윈도우에 배정되지 않은 키 번호(vk97~vk99)만 쓴다.
T_Out := EnvGet("QI_TEST_OUT")
A_IconHidden := true
; 시험 키를 보내려는 것은 적기만 한다. 그 밖의 것은 쓰는 사람이 실제로 누른 키를 본 스크립트가 다시 보내 주는 것이므로,
; 실제로 보내서 쓰는 사람의 타자가 빠지지 않게 한다 (무슨 키인지는 적지 않는다).
Send(keys) {
    if keys ~= "i)sc0?76|sc0?6[b-e]|sc15d|vk9[7-9]|vkd8|vke8|vk5d"
        return T_Log("Send|" keys)
    ; 시험이 누르고 있을 키로 쓰는 오른쪽 Ctrl 을 떼거나 다시 누르는 것은 적고, 실제로도 보낸다 (그래야 윈도우가 아는 키 상태가 따라온다)
    ; "{Blind}" 만 보내는 것은 키를 보내지 않는다 (AutoHotkey 가 눌러 둔 키로 기억한 것을 지우게 하는 것). 그것도 적는다
    T_Log(keys ~= "i)^\{Blind\}(\{(RControl|vkA3sc11D|vkA1sc136) (up|DownR)\})?$" ? "Mod|" keys : "User")
    SendEvent(keys)
}
; 긴 글을 써 넣는 데 걸리는 시간을 흉내 낼 때는 그만큼 기다린다 (그동안 누른 키는 줄을 선다)
T_TypeMs := Integer(EnvGet("QI_TEST_TYPE_MS") || 0)
SendText(text) {
    T_Log("SendText|" text)
    if T_TypeMs
        Sleep T_TypeMs
}
OnError T_Error
OnMessage 0x5555, (*) => (TogglePause(), T_Log("Paused|" Paused))
; SC06B 자리의 키를 다른 키 번호(wParam)로 다시 저장한다: 설정 창의 저장이 하는 일 그대로.
; lParam 이 1 이면 먼저 지운 뒤(설정 창의 지우기가 하는 일 그대로) 새로 넣는다.
OnMessage 0x5557, T_Role
T_Role(vk, how, *) {
    old := Items["SC06B"], data := LoadData(old.id)
    if how {
        try FileDelete DataDir "\" old.id ".dat"
        Items.Delete(old.sc)
        Watch(old.sc, false)
    }
    item := NewItem(vk, 0x6B, data.name)
    SaveData(item.id, data.name, data.text)
    if !how && old.id != item.id
        try FileDelete DataDir "\" old.id ".dat"
    Items[item.sc] := item
    Watch(item.sc)
    T_Log("Role|" IsMenuKey(item.sc))
    return 1
}
T_Hook := InputHook("V L0 I1")
T_Hook.KeyOpt("{All}", "N")
; 시험 키가 통과했으면 그 자리를 적는다. 쓰는 사람이 누른 다른 키는 무슨 키인지 적지 않고, 눌렀다는 것만 적는다
; (그 순간의 시험은 타자와 겹쳐 판정할 수 없으므로 다시 한다).
; 오른쪽 Ctrl(키 번호 A3)은 시험이 누르고 있을 키로, 오른쪽 Shift(A1)는 함께 누르는 키로 쓰므로 적지 않는다.
T_Hook.OnKeyDown := (hook, vk, sc) => (vk >= 0x97 && vk <= 0x99) ? T_Log("Pass|" Format("SC{:03X}", sc)) : vk != 0xD8 && vk != 0xA3 && vk != 0xA1 && T_Log("User")
; 메뉴 키 자리는 뗀 신호가 통과했는지도 적는다 (윈도우는 메뉴 키를 뗀 신호만 받아도 바로 가기 메뉴를 연다)
T_Hook.OnKeyUp := (hook, vk, sc) => vk = 0x97 && (sc = 0x15D || sc = 0x06B) && T_Log("PassUp|" Format("SC{:03X}", sc))
T_Hook.Start()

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
