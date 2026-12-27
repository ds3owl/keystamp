; 시험용. 시험 키(실제 키보드에 없는 자리)가 어느 프로그램에도 닿지 않게 삼킨다.
; 시험할 스크립트보다 먼저 켠다. 나중에 켠 쪽이 키를 먼저 받으므로, 시험할 스크립트가 통과시킨 키만 여기서 사라진다.
#Requires AutoHotkey v2.0
#SingleInstance Force
#NoTrayIcon
Persistent
A_MaxHotkeysPerInterval := 5000
for sc in ["SC076", "SC06E", "SC06D", "SC06C", "SC06B"] {
    Hotkey "*" sc, (*) => 0
    Hotkey "*" sc " up", (*) => 0
}
; 메뉴 키 자리(sc 15D)는 실제 키보드에 있으므로 자리로 잡지 않는다. 시험은 그 자리를 윈도우에 배정되지 않은 키 번호(vk97)로 보내므로 그 번호로 잡는다.
Hotkey "*vk97", (*) => 0
Hotkey "*vk97 up", (*) => 0
