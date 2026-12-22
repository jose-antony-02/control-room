<p align="center"><img src="app/ui/logo.png" width="110" alt="Control Room logo"></p>

# Control Room

[![CI](https://github.com/jose-antony-02/control-room/actions/workflows/ci.yml/badge.svg)](https://github.com/jose-antony-02/control-room/actions/workflows/ci.yml)

**See what your Windows PC is doing, in plain words.**

Is your PC slow? Control Room shows you why, and what to do about it.
No technical knowledge needed. Nothing to install.

![Overview tab: a health score and the top things to fix](docs/screenshot-overview.png)

![Running now tab: every program, what it is, and whether it is safe to turn off](docs/screenshot-running.png)

## What you get

| Tab | What it tells you |
|---|---|
| **Overview** | A health score, and the top 3 things to fix. |
| **Running now** | Every program running, how much memory it uses, and what it is. |
| **Startup** | What starts by itself when Windows starts. |
| **Installed apps** | Everything installed, with size. A button opens Windows' uninstall page. |
| **AI tools** | Only shows if you use Claude Code or Ollama. Where your AI limit goes. |

Next to each program you will see a small label:

- 🟢 **Needed**: Windows or other apps need it. Leave it.
- 🟡 **Your choice**: Safe to turn off if you don't use it.
- 🔴 **Check first**: Search for it before you decide.

## Install (3 minutes)

You don't need Git, Node.js or an account.

**1. Download**
Open the [Releases page](https://github.com/jose-antony-02/control-room/releases/latest).
Under **Assets**, click **Control-Room-v1.0.3.zip**.

**2. Unzip**
Right-click the ZIP file. Click **Extract All…**, then **Extract**.
Pick a short place, like your Desktop or `C:\Control Room`.

**3. Start**
Open the folder. Double-click **Start Control Room.cmd**.
A small compass icon appears next to your clock. Click it.

That's it. Close the window and Control Room stops using memory.

> **Windows shows a blue "protected your PC" box?**
> Click **More info**, then **Run anyway**.
> Windows does that for any new program. You can read every line of our code to check it.

The icon is green, amber or red. It shows how full your memory is.
It may hide under the **^** arrow by the clock. Drag it out to keep it visible.

**Optional: add a shortcut.**
Double-click **Add Shortcut.cmd**.
You get a shortcut on your Desktop and in the Start menu. Nothing starts with Windows.

## Update

Download the newest ZIP from the Releases page. Replace the old folder with the new one.

## Remove it

1. Right-click the compass icon, then **Quit**.
2. Delete the Control Room folder.
3. Delete the shortcuts, if you made them.
4. Optional: delete the folder `%LOCALAPPDATA%\ControlRoom` (a small window profile).

Nothing else was installed, so nothing else is left behind.

## Troubleshooting

**The window says "Starting Control Room…" for a long time.**
The first start after a download is slower, because Windows checks new files. Your PC may also be busy, usually because memory is almost full. Wait up to 2 minutes. If it still does not open, close the window and click the icon again. Closing a few programs first helps a lot.

**The window says "Reading your PC…" for more than a minute.**
Close the window. Click the compass icon again.

**It says "lost contact".**
Close the window. Click the compass icon again. Control Room also tries to fix this by itself.

**I can't see the compass icon.**
Click the **^** arrow by the clock. Drag the icon out.

**Still stuck?**
Press **Windows key + R**, type `%LOCALAPPDATA%\ControlRoom`, press Enter.
Open an [issue](https://github.com/jose-antony-02/control-room/issues) and paste the last lines of `tray.log` and `server.log`.
They only contain times and errors, no personal information.

## Is it safe?

- It only **reads** information. It changes nothing on your PC.
- It runs **only on your PC**. It sends nothing to the internet.
- The buttons only open Windows' own settings pages. Windows asks before anything changes.
- Nothing starts with Windows. You open it when you want it.

## Common questions

**My memory is red. What now?**
Close programs you don't use. Browsers use the most. Restart your PC if it has been on for days.

**Can it close programs for me?**
No, on purpose. You stay in control. It shows you what is there, and you choose.

**A program is not explained.**
Search its name online before you turn it off. You can also [add it to our list](CONTRIBUTING.md).

**Does it work on Windows 10?**
It should. We tested on Windows 11. Please tell us if something breaks.

## Details (only if you are curious)

<details>
<summary>How it works</summary>

- `app/Server.ps1` is a small web server in PowerShell. It listens on `localhost` only.
- `app/ui/index.html` is the page you see. It asks the server for numbers.
- `app/Tray.ps1` is the compass icon. It starts and stops the server.
- `app/data/known-programs.json` is the plain-English list.
- It needs only PowerShell 5.1 and Microsoft Edge. Both come with Windows 11.
- If Edge is missing, it opens your normal browser.

</details>

<details>
<summary>The optional AI tab</summary>

If it finds Claude Code, Codex or Ollama, an **AI tools** tab appears. It shows which AI programs are running and how much memory they use.
For Claude Code usage it also needs [Node.js](https://nodejs.org). Without Node.js, everything else still works.
Usage numbers are an **estimate**. Claude does not publish its exact limit formula.

</details>

<details>
<summary>Known limits</summary>

- The Startup tab shows what Windows reports. It can miss items in the Task Scheduler.
- It does not measure internet use or battery health yet.
- Tested on Windows 11 only.

</details>

## Help us

Add a program to the explanation list. It takes 2 minutes. See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

MIT. Free to use, share and change. See [LICENSE](LICENSE).
