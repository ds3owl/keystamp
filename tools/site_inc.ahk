; 사이트에 실을 그림을 뽑을 때 쓴다. /include 로 본 스크립트 앞에 끼운다.
; 키를 지켜보지도 가로채지도 않게 하고(단축키와 InputHook 을 끈다), 설정 창을 화면 밖 자리에 포커스 없이 띄운다.
; 그래서 쓰는 사람의 화면에 아무것도 보이지 않고, 가짜 자료에 넣어 둔 키(P, A 등)를 눌러도 아무 일도 일어나지 않는다.
T_Out := EnvGet("QI_TEST_OUT")
A_IconHidden := true
Hotkey(*) => 0
InputHook.Prototype.DefineProp("Start", {Call: (*) => 0})
OnError (err, mode) => (FileAppend("ERROR|" err.Message "`n", T_Out, "UTF-8-RAW"), 1)
SetTimer () => (BuildEntry(), Entry.Opt("+Owner"), Entry.Show("NA x-20000 y-20000"), FileAppend("Built|" Entry.Hwnd "`n", T_Out, "UTF-8-RAW")), -700
