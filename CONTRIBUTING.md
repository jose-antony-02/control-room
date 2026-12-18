# Help us explain more programs

The easiest way to help: add a program to our plain-English list.

## How (2 minutes)

1. Open `app/data/known-programs.json`.
2. Copy an existing entry and change it:

```json
{ "re": "^spotify", "name": "Spotify", "says": "Music app. It does not need to start with Windows.", "verdict": "choice" }
```

| Field | Meaning |
|---|---|
| `re` | A pattern for the program's name. Not case-sensitive. |
| `name` | A friendly name. |
| `says` | **One short sentence.** Plain words. No jargon. |
| `verdict` | `keep` = needed. `choice` = safe to turn off. `check` = look it up first. |

3. Open a pull request, or open an issue with the program name and what it does.

## Rules

- Be honest. If you are not sure, use `check`.
- Never mark something `keep` or `choice` unless you are sure. Wrong advice can break a PC.
- Keep it short. Most people will not read long text.

## Reporting a bug

Open an issue. Tell us your Windows version and what you saw. No personal information, please.
