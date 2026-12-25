; 설치 시험(setup_test.py)이 Keystamp.ahk 자리에 넣는 껍데기. 키를 지켜보지 않고 창도 띄우지 않는다.
; 켜질 때 자기 폴더 이름과 받은 인자를 시험 폴더의 launched.txt 에 적고, 시험이 끝낼 때까지 켜져 있다.
; "/link <파일>" 을 받으면 Keystamp.ahk 의 SetAutoStart 와 같은 방법으로 자동 시작 바로 가기만 만들고 끝난다.
; 설치 프로그램은 스크립트 안에 /resume 이라는 글자가 있는지로 그 인자를 아는 판인지 가린다. 이 껍데기는 아는 판이다.
#Requires AutoHotkey v2.0
#SingleInstance Off
#NoTrayIcon
Persistent
OnError (err, mode) => 1
if A_Args.Length = 2 && A_Args[1] = "/link" {
    FileCreateShortcut A_AhkPath, A_Args[2], A_ScriptDir, '"' A_ScriptFullPath '" /background', "Keystamp", A_ScriptDir "\Keystamp.ico"
    ExitApp
}
SplitPath A_ScriptDir, &S_Folder
S_Args := ""
for S_Arg in A_Args
    S_Args .= S_Arg " "
loop 100 {
    try {
        S_File := FileOpen(A_ScriptDir "\..\launched.txt", "a", "UTF-8-RAW")
        S_File.Write(S_Folder "|" Trim(S_Args) "`n")
        S_File.Close()
        break
    }
    Sleep 15
}
SetTimer () => ExitApp(), -300000     ; 시험이 끝내지 못했을 때를 대비해 5분 뒤 스스로 끝난다
