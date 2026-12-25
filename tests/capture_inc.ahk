; 시험용. /include 로 본 스크립트 앞에 끼운다.
; 설정 창을 보이지 않게 만들어 두고, '키 고르기'가 창이 앞에 있는 것으로 알게 한다. 그래서 창을 띄우거나 포커스를 가져가지 않고 키 고르기를 시험할 수 있다.
; 써 넣으려는 것은 실제로 보내지 않고 파일에 적는다.
T_Out := EnvGet("QI_TEST_OUT")
A_IconHidden := true
; 시험 키를 보내려는 것은 적기만 한다. 그 밖의 것은 쓰는 사람이 실제로 누른 키를 본 스크립트가 다시 보내 주는 것이므로,
; 실제로 보내서 쓰는 사람의 타자가 빠지지 않게 한다 (무슨 키인지는 적지 않는다).
Send(keys) => keys ~= "i)sc0?76|sc0?6[c-e]|vk9[7-9]|vkd8|vke8" ? T_Log("Send|" keys) : (T_Log("User"), SendEvent(keys))
SendText(text) => T_Log("SendText|" text)
WinActive(*) => 1
OnError T_Error
SetTimer () => (BuildEntry(), T_Log("Built|" Entry.Hwnd)), -700

T_Log(line) => FileAppend(line "`n", T_Out, "UTF-8-RAW")

T_Error(err, mode) {
    T_Log("ERROR|" err.Message "|" err.What "|" err.Line)
    return 1
}
