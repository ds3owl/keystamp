; 시험용. /include 로 본 스크립트 앞에 끼운다.
; 본 스크립트가 써 넣으려는 것을 실제로 보내지 않고 파일에 적는다. 그래서 시험 중에 어느 창에도 글이 써지지 않는다.
; 시험 키는 윈도우에 배정되지 않은 키 번호(vk97~vk99)만 쓴다.
T_Out := EnvGet("QI_TEST_OUT")
A_IconHidden := true
; 시험 키를 보내려는 것은 적기만 한다. 그 밖의 것은 쓰는 사람이 실제로 누른 키를 본 스크립트가 다시 보내 주는 것이므로,
; 실제로 보내서 쓰는 사람의 타자가 빠지지 않게 한다 (무슨 키인지는 적지 않는다).
Send(keys) => keys ~= "i)sc0?76|sc0?6[c-e]|vk9[7-9]|vkd8|vke8" ? T_Log("Send|" keys) : (T_Log("User"), SendEvent(keys))
SendText(text) => T_Log("SendText|" text)
OnError T_Error
OnMessage 0x5555, (*) => (TogglePause(), T_Log("Paused|" Paused))
T_Hook := InputHook("V L0 I1")
T_Hook.KeyOpt("{All}", "N")
; 시험 키가 통과했으면 그 자리를 적는다. 쓰는 사람이 누른 다른 키는 무슨 키인지 적지 않고, 눌렀다는 것만 적는다
; (그 순간의 시험은 타자와 겹쳐 판정할 수 없으므로 다시 한다).
T_Hook.OnKeyDown := (hook, vk, sc) => (vk >= 0x97 && vk <= 0x99) ? T_Log("Pass|" Format("SC{:03X}", sc)) : vk != 0xD8 && T_Log("User")
T_Hook.Start()

T_Log(line) => FileAppend(line "`n", T_Out, "UTF-8-RAW")

T_Error(err, mode) {
    T_Log("ERROR|" err.Message "|" err.What "|" err.Line)
    return 1
}
