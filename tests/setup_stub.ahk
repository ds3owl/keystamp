; 설치 시험(setup_test.py)이 Keystamp.ahk 자리에 넣는 껍데기. 키를 지켜보지 않고 창도 띄우지 않는다.
; 켜질 때 받은 인자를 시험 폴더의 launched.txt 에 적고, 시험이 끝낼 때까지 켜져 있다.
#Requires AutoHotkey v2.0
#SingleInstance Off
#NoTrayIcon
Persistent
OnError (err, mode) => 1
S_Args := ""
for S_Arg in A_Args
    S_Args .= S_Arg " "
loop 100 {
    try {
        S_File := FileOpen(A_ScriptDir "\..\launched.txt", "a", "UTF-8-RAW")
        S_File.Write("start|" Trim(S_Args) "`n")
        S_File.Close()
        break
    }
    Sleep 15
}
SetTimer () => ExitApp(), -120000     ; 시험이 끝내지 못했을 때를 대비해 2분 뒤 스스로 끝난다
