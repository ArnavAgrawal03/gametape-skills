# Gametape skill

Ask your coding agent what you worked on, find a recorded moment, or inspect
your daily activity log. The skill reads your own recordings through the
[Gametape](https://gametape.morphik.ai) API.

## Install

With Node.js 22.20 or newer and npm installed, run:

```bash
npx skills add ArnavAgrawal03/gametape-skills --skill gametape --global
```

Choose your agent when prompted. To select agents explicitly:

```bash
npx skills add ArnavAgrawal03/gametape-skills --skill gametape --global --agent claude-code codex cursor
```

The bundled scripts require Bash, curl, and Python 3 on macOS or Linux.
Restart your agent if it does not discover the new skill.

You can also download a tagged source archive from this repository and copy
the complete `skills/gametape` folder into your agent's personal skills
directory. Manual installations need to be replaced manually when updating.

## Sign in

Ask your agent:

> Set up the Gametape skill.

It will ask for your Gametape account email and a one-time code sent to that
address. Claude Code also supports `/gametape setup`; Codex supports
`$gametape setup`.

Your credential stays at `~/.config/gametape/token`, outside the installed
skill. Updating the skill preserves your login. The credential has read and
upload access to your account; the query wrapper only reads data. You can
revoke the coding-agent device independently of your recorder.

Then try:

- "What did I work on yesterday?"
- "What was I doing around 3pm?"
- "Find the recording where I was debugging the upload issue."

## Update

For installations made with the Skills CLI:

```bash
npx skills update gametape --global
```

Updates are explicit. Publishing a release does not replace your local copy
until you update. The default branch contains the latest released skill;
version tags such as `v1.0.0` preserve older releases. See [CHANGELOG.md](CHANGELOG.md)
for changes and `skills/gametape/VERSION` for the installed version.

## Configuration

The default API is `https://gametape.morphik.ai`. For a self-hosted instance,
set `GAMETAPE_BASE_URL`. Set `GAMETAPE_TOKEN_FILE` to use a different token
file, or provide `GAMETAPE_TOKEN` through your environment. Do not put
credentials in the skill folder.

The API currently uses America/Los_Angeles calendar days.

## Development

This repository is published automatically from Gametape's development
repository. It contains the installable skill and release documentation.
Report problems through this repository's issues.
