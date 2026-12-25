; 시험용. 시험 자리의 키가 여기까지 오는지 적는다. 둘을 켠다: 삼키는 스크립트(drive_sink.ahk)보다 먼저 켠 것은 키를 받지 못해야 하고,
; 나중에 켠 것은 받아야 한다 (나중에 켠 쪽이 키를 먼저 받는다).
#Requires AutoHotkey v2.0
#SingleInstance Off
#NoTrayIcon
Persistent
P_Hook := InputHook("V L0")
P_Hook.KeyOpt("{All}", "N")
P_Hook.OnKeyDown := (hook, vk, sc) => (sc >= 0x6B && sc <= 0x6E || sc = 0x76) && P_Seen()
OnError (err, mode) => 1        ; 오류 창이 쓰는 사람의 화면에 뜨지 않게 한다

; 시험이 이 파일을 읽는 순간과 겹쳐도 써지게 공유 모드로 열고, 그래도 안 되면 잠깐 뒤에 다시 한다
P_Seen() {
    loop 100 {
        try {
            f := FileOpen(A_Args[1], "a", "UTF-8-RAW")
            f.Write("Seen`n")
            f.Close()
            return
        }
        Sleep 15
    }
}
P_Hook.Start()
