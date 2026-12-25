; 시험용. 시험 자리의 키가 여기까지 오는지 적는다. 둘을 켠다: 삼키는 스크립트(drive_sink.ahk)보다 먼저 켠 것은 키를 받지 못해야 하고,
; 나중에 켠 것은 받아야 한다 (나중에 켠 쪽이 키를 먼저 받는다).
#Requires AutoHotkey v2.0
#SingleInstance Off
#NoTrayIcon
Persistent
P_Hook := InputHook("V L0")
P_Hook.KeyOpt("{All}", "N")
P_Hook.OnKeyDown := (hook, vk, sc) => (sc >= 0x6C && sc <= 0x6E || sc = 0x76) && FileAppend("Seen`n", A_Args[1], "UTF-8-RAW")
P_Hook.Start()
