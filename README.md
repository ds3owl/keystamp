# Keystamp

Keystamp is a free, open-source text expander for Windows 10 and 11. It types saved text with one key: hold a key and press another, or long-press a key. [Website](https://ds3owl.github.io/keystamp/)

Put a piece of text on a key: a customs number on P, a bank account on A, an email address on F9. Keystamp types it at the cursor. There is no list to open and nothing to search.

<img src="docs/keys.en.png" width="340" alt="The Keystamp settings window">

## Two ways to type

1. **Hold one key and press another.** You choose the key to hold, for example Caps Lock or the left Windows key. Hold it and press P. The text saved on P is typed.
2. **Long press.** Press P alone a little longer (0.35 s by default). A short tap still types `p` as usual.

Both ways work at the same time. You can turn long press off, and you can change its time.

The key you hold keeps its own job. Tap it alone and it does what it always did: Caps Lock still turns Caps Lock on. It acts when you release the key, and only if you release it within half a second. Ctrl, Shift, Alt and Windows keys work as usual while you hold them, with one exception: if you hold Ctrl and press a key that has text, the text is typed and that shortcut is not sent.

Other shortcuts that use the same keys still work. With the left Windows key as the key to hold and text on S, Windows + S types the text and Windows + Shift + S still opens Windows screen capture. Shortcut buttons on a keyboard or mouse, such as a screen capture, search or copy button, still do their own job too: they send the whole shortcut at once, and Keystamp lets it through. A macro that waits between its keys looks the same as your fingers, so it types the text.

If the key to hold is not one of those keys, shortcuts that contain it work as well. With Tab as the key to hold, Alt + Tab still switches windows. With a lock key such as Caps Lock, Shift alone does not count, so you can still type the text just after a capital letter.

## Install

1. Download `Keystamp-Setup-x.y.z.exe` from the [Releases](../../releases/latest) page and run it.
2. Click **Install**. When the installer finishes, the settings window opens.

Keystamp needs 64-bit Windows 10 or 11. The installer does not need administrator rights. It installs Keystamp for your Windows account and adds it to the Start menu.

The download is not code-signed. Windows SmartScreen or your antivirus may show a warning the first time.

Keystamp is also in the [Microsoft Store](https://apps.microsoft.com/detail/9PP8W3RDJ99T?cid=readme). The Store version is signed by Microsoft, and the Store updates it.

## Set up

1. On the **Keys** tab, click **Choose key** under *Key to hold*. Then press and release the key you want.
   - Letter, number and symbol keys and Space cannot be chosen.
   - The Fn key cannot be chosen. Fn is handled inside the keyboard and Windows never sees it.
2. Click the second **Choose key** and press the key that will hold your text. Give it a name, type the text and click **Save**.
   - If the two keys together are already a common shortcut, a warning says what your text replaces. For example, with the left Windows key as the key to hold, text on S replaces Search.

Keystamp stays in the tray. Click the tray icon to open the settings window again. Closing the window does not exit Keystamp. To exit, choose **Exit** in the tray menu.

## Settings

- **Type by long-pressing a key that has text**: turns long press on or off. You can set the time from 0.2 s to 1 s.
- **Programs where long press is off**: add programs in which you hold keys down, such as games or drawing tools. Full-screen programs and Steam, Epic and Riot games are skipped without adding them.
- **Start when Windows starts**: on by default. It puts a shortcut in your Startup folder.
- **Pause** in the tray menu turns Keystamp off until you turn it on again, exit Keystamp and open it again, or restart Windows.

## How long press stays out of your way

- Long press starts only when you have not typed a character for 0.7 s. Normal typing is not delayed, except the first character after such a pause: if its key has text, it appears when you release the key.
- Long press is ignored while Ctrl, Shift, Alt or a Windows key is down.
- Keys that normally repeat while held (Backspace, the arrow keys, Enter and so on) can hold text too. A long press on such a key then types the text instead of repeating. Keystamp tells you this when you choose one.

Keys are matched by their position on the keyboard, so the same keys work in every input language.

## Where your text is kept

- Your text is in `%LOCALAPPDATA%\Keystamp`, one file for each key. Each file is encrypted with Windows DPAPI for your Windows account.
- The Microsoft Store version keeps the same files in its own app data folder under `%LOCALAPPDATA%\Packages`.
- The settings window does not show saved text again. To change it, type the new text and save.
- Keystamp does not use the clipboard and makes no network connections.
- On a new PC, or after you reinstall Windows, the files cannot be read. Enter your text again.

Keystamp is a convenience tool, not a password manager. Anyone who can use your unlocked Windows session can make it type your saved text. Other programs that run under your account can ask Windows to decrypt the files. Decide what to store with that in mind.

## Limits

- Keystamp cannot type into programs that run as administrator. Windows blocks this.
- If a Windows key is the key to hold, Windows + L still locks the screen, and Windows + G still opens the Game Bar if it is installed. Long-press L or G to type the text on it.
- The text for a key is one line.
- The text is typed as keystrokes into the window that has the focus.

## Uninstall

In Windows, open **Settings > Apps > Installed apps** and uninstall **Keystamp**. This stops Keystamp and removes the program, its Start menu entry and its start-with-Windows shortcut.

Your saved text stays in `%LOCALAPPDATA%\Keystamp`. To remove it, delete that folder.

If you installed Keystamp from the Microsoft Store, Windows removes your saved text together with the app.

## Build and test

```
powershell -ExecutionPolicy Bypass -File build-setup.ps1
```

`build-setup.ps1` builds the installer, `dist\Keystamp-Setup-x.y.z.exe`. It needs Inno Setup 6. It runs `build.ps1` first, which downloads the official AutoHotkey v2 zip, checks its SHA-256 and writes the program files to `dist\Keystamp`.

`build-msix.ps1` builds the Microsoft Store package from the same files. It needs the Windows SDK.

The tests need Python 3 on Windows. They use made-up text and their own data folder.

```
python tests\desk.py tests\gui_test.py dist\Keystamp\Keystamp.exe dist\Keystamp\Keystamp.ahk
python tests\desk.py tests\logic_test.py dist\Keystamp\Keystamp.exe dist\Keystamp\Keystamp.ahk
python tests\desk.py tests\pick_test.py dist\Keystamp\Keystamp.exe dist\Keystamp\Keystamp.ahk
python tests\desk.py tests\single_test.py dist\Keystamp\Keystamp.exe dist\Keystamp\Keystamp.ahk
python tests\drive_test.py dist\Keystamp\Keystamp.exe dist\Keystamp\Keystamp.ahk
python tests\capture_test.py dist\Keystamp\Keystamp.exe dist\Keystamp\Keystamp.ahk
python tests\store_test.py
python tests\setup_test.py
```

- `gui_test`, `logic_test`, `pick_test` and `single_test` run on a hidden desktop and use window messages only. They do not read or send keys, so you can run them while you work.
- `store_test` checks the Microsoft Store package. It needs Developer Mode in Windows. It registers a test package, checks that start at sign-in works through the package, and removes the test package. It does not read or send keys.
- `setup_test` checks the installer. It builds an installer under a test name, installs it into a test folder, installs it again over a running copy, and uninstalls it. In place of the Keystamp script it installs a stub that does not read keys. It does not touch a Keystamp that you use.
- `drive_test` and `capture_test` send real key events that keyboards do not send (`drive_test` also sends right Ctrl and right Shift), and a helper script stops those events before they reach other programs. During these two tests, the keys you type still reach your programs.

## License

Keystamp is under the MIT License. See [LICENSE](LICENSE).

`Keystamp.exe` in the installer is the unmodified AutoHotkey v2 program, renamed. AutoHotkey is under the GNU GPL v2. See [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md).
