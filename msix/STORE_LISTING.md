# Microsoft Store listing — Keystamp

Copy each block into Partner Center › Keystamp › Store listings › English (United States). The listing is English only;
the app itself is in English and Korean. Screenshots (1-hero.png, 2-keys.png, 3-settings.png, 1920×1080) and the 300×300
logo are written to `dist\store\` by `tools\store_shots.py` (not committed).

## Shared fields (Partner Center › Properties / Age ratings / Pricing)

| Field | Value |
|---|---|
| Category | Productivity (subcategory: none) — alternative: Utilities & tools |
| Privacy policy URL | https://ds3owl.github.io/keystamp/privacy.html |
| Website | https://ds3owl.github.io/keystamp/ |
| Support contact | https://ds3owl.github.io/keystamp/#faq |
| Copyright | Copyright © 2026 ds3owl |
| Additional license terms | Open source under the MIT License — source: https://github.com/ds3owl/keystamp. Keystamp.exe is the unmodified AutoHotkey v2 program, which is under the GNU GPL v2 — source: https://github.com/AutoHotkey/AutoHotkey |
| System requirements | Windows 10 version 1809 or later, or Windows 11 (x64) · a keyboard |
| Age rating (IARC questionnaire) | No violence, sexual content, gambling, profanity, user-generated content shared between users, or purchases of digital goods → expected rating **3+ / Everyone** |
| Pricing | **Free** — no in-app purchases, no ads |
| Markets | All |

### Restricted capabilities — justification (Partner Center asks for these)

- **runFullTrust**: Keystamp is a desktop (Win32) app built on AutoHotkey. It uses a low-level keyboard hook to notice the
  keys the person chose, and types the person's saved text into the window that has the focus. Both need a full-trust process.

### Notes for certification (Partner Center › Submission options)

> Keystamp types text the person saved on a key. No account or sign-in is needed, and the app makes no network connections.
>
> To test: launch Keystamp; its settings window opens.
> 1. Under "Key to hold", click "Choose key" and press Caps Lock.
> 2. Under "Text for each key", click "Choose key" and press F9. Type a name and some text, then click "Save".
> 3. Open Notepad. Hold Caps Lock and press F9, or press F9 alone for about half a second. The saved text is typed.
>
> The app stays in the notification area. Click its icon to open the settings window again; right-click it for "Pause" and "Exit".
>
> System behaviour: Keystamp.exe is the unmodified AutoHotkey v2 program (open source, GNU GPL v2). It runs Keystamp.ahk,
> the script in the package (open source, MIT). The script uses a low-level keyboard hook (WH_KEYBOARD_LL) only to notice
> the chosen keys and how long a key is held. Key presses are never recorded, stored or sent. The saved text is kept in the
> app's local data folder, one file for each key, encrypted with Windows DPAPI. The text is typed as keystrokes (SendInput);
> the clipboard is not used. Keystamp cannot type into windows of programs that run as administrator.
> It starts with Windows through the package's StartupTask, which the person can turn off in the settings window
> ("Start when Windows starts") or in Settings › Apps › Startup. When Windows starts it, no window is shown.

---

## English (en-us)

**Product name**: Keystamp

**Short description**: A text expander for Windows that works with one key. Save your email address, bank account number or any line of text on a key, then hold a key and press it, or long-press it.

**Description** *(required)*:
Keystamp is a text expander for Windows that types saved text with one key: your email address on F9, a bank account on A. There is no abbreviation to remember.

Put text on a key once, and Keystamp types it where the cursor is. There is no list to open and nothing to search.

Two ways to type, both active at the same time:
• Hold one key and press another. You choose the key to hold, for example Caps Lock. Hold it and press P, and the text saved on P is typed.
• Long press. Press P alone a little longer. A short tap still types "p" as usual.

Long press stays out of your way. It only counts when you have not typed a character for 0.7 seconds, so typing is not delayed, except the first character after such a pause. It is skipped in full-screen programs and in Steam, Epic and Riot games, and you can add other programs to the list. You can change the long-press time or turn long press off.

Your text stays on your PC, one file for each key, encrypted with Windows DPAPI for your Windows account. The text is typed as keystrokes, so the clipboard is not used. Keystamp makes no network connections and has no account.

Keystamp is a convenience tool, not a password manager: anyone who can use your unlocked Windows session can make it type your saved text.

Good to know: the Fn key cannot be used, because Fn is handled inside the keyboard and Windows never sees it. Keystamp cannot type into programs that run as administrator. The text for a key is one line.

Free and open source (MIT). English and Korean.

**Features**:
- Hold a key you choose and press a key that has text
- Or long-press a key that has text
- Put text on almost any key by pressing it
- Long press can delay only the first character after a pause
- Skips long press in games and in programs you list
- Text is encrypted and stays on your PC
- No clipboard, no network connections, no account
- Pause from the tray menu
- English and Korean

**Search terms** (max 7): text expander · snippets · hotkey · long press · type text with one key · text replacement · email address shortcut

**What's new** (0.1.3):
Fixes only.
• The Menu key as a key that has text: the shortcut menu no longer opens after your text is typed. A key that arrives as the Menu key from another position, for example from a key remapping program, is handled the same way. If such a key already has text, choose the key again and save.
• If you open Keystamp again while it is paused, it stays paused.
• If the installer version and the Store version are both on one PC and both are 0.1.3 or later, the one you open takes over Pause from the one that was running.
• If the Keystamp data folder is deleted while Keystamp runs, saving text or settings makes the folder again.
