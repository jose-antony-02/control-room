# 🧭 Control Room

**See what your Windows PC is doing, in plain words.**

Is your PC slow? Control Room shows you why, and what to do about it.
No technical knowledge needed. Nothing to install.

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

## Start in 1 minute

1. Click the green **Code** button, then **Download ZIP**.
2. Unzip it. Double-click **Start Control Room.cmd**.
3. A small compass icon appears next to your clock. Click it.

That's it. Close the window and Control Room stops using memory.

> **Windows shows a blue "protected your PC" box?**
> Click **More info**, then **Run anyway**.
> Windows does that for any new program. You can read every line of our code to check it.

The icon is green, amber or red. It shows how full your memory is. The icon may hide under the **^** arrow by the clock. Drag it out to keep it visible.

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
