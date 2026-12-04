# agent-relay-kit

An installable workflow kit that keeps AI agents working by the rules as they hand work to each other: check in before starting, hand off between sessions, and delegate across windows and agents with fixed rules and templates, written as verifiable, auditable rule files that are kept fresh.

"Relay" here means the rules of the collaboration process, not messaging code: messages travel over Claude Code's built-in cross-session messaging, and this repo ships no messaging code or protocol. Currently implemented for Claude Code.

Status: Maintained

English | [繁體中文](README.md)

This file is a translation of [README.md](README.md); if the two differ, the Traditional Chinese version is correct. Only this README is in English: the rules, skills, and docs it links to are written in Traditional Chinese.

## Screenshots

![Kick-off check-in table in a terminal: each file that was read, its last-updated date, three key points, and the next task](docs/ko-checkin.png)

After you type `/ko` in a new session, the model must read the handoff file and every file it names, then report this check-in table before it starts work; if it cannot write the key points, it has not read the file.

## Features

The three things at the core of this system:

- **Check in before starting**: in a new session, `/ko` makes the model read the handoff file `HANDOFF.md` and the required files, report a check-in table, then stop and wait for instructions. Skimming the headings and saying "done reading" does not pass
- **Three tiers for rule changes**: 🟢 change freely / 🟡 propose first / 🔴 hands off. The tiers set who may edit a rule file and what has to happen before the edit
- **Rubrics with real positive and negative examples**: every rubric comes with a positive and a negative example from something that actually happened, so weaker models have a situation to compare against

Other features:

- `/setup` onboards a project: it asks for the reply language, the notes structure (profile), and the notes location, then creates the handoff file and the notes skeleton
- `/audit-workflow` scans the rule files, external notes, and project docs for stale information; it only reports and never edits on its own
- Hooks require a task card before a new task, scan settings files for plaintext secrets at session start, and block `sed -i` and direct calls to `python`
- `bootstrap.sh` deploys the system to multiple projects through symlinks, with personal settings kept apart from team settings
- Known limitations: the rules are written in Traditional Chinese, so the model can follow them but a reader who does not read Chinese cannot review what they tell it to do; hooks, skills, and `CLAUDE.md` auto-loading work only in Claude Code

## My Role

- Built entirely by me: the design and trade-offs of the system, the decision on and acceptance of each rule, and the rollout and corrections in real projects. AI tools assisted with the writing.

## Tech Stack

- Claude Code: `CLAUDE.md`, skills, subagents, hooks, settings
- Bash: every script is written to run on bash 3.2, the version that ships with macOS
- jq: hooks use it to parse the JSON that Claude Code passes in
- Node.js: the doc reference checker `tools/checkDocRefs.mjs` (zero dependencies)
- Markdown: rule files, skills, templates

## Design Decisions

- **"I read it" has to be checkable**: a model saying "done reading" is an internal state nobody can see, so `/ko` requires it to report each file's last-updated date and three key points, which turns reading into behavior you can check. The cost is one extra step at every kick-off; in return, work never starts with the rules unread.
- **Three tiers for rule changes**: rule files take effect immediately through symlinks, so one bad edit affects the sessions of every project at once. Only changes like adding an example or fixing a typo can be made freely; changing a rubric needs a diff proposal first; the deploy script and the hooks structure need the user's explicit authorization.
- **Rubrics with real positive and negative examples**: weaker models cannot act on an abstract line like "keep quality high". Every rubric comes with a positive and a negative example from something that actually happened, so the model has a situation to compare against.
- **Personal settings do not live in this repo**: one system has to serve many projects, and personal preferences should not go into a team's version control. So personal settings sit in a separate directory and `bootstrap.sh` deploys them by symlink; without such a directory, the templates in `templates/` are copied instead.
- **Not packaged as a Claude Code plugin**: a plugin cannot deploy `rules/` or the `@import` of personal settings, and it would put every slash command under a namespace and so rename it. The core therefore stays deployed by `bootstrap.sh`.

## Getting Started

### Requirements

- macOS (the scripts are written to run on the built-in bash 3.2)
- Claude Code (install it by following the official instructions)
- git, jq

### Installation

```bash
git clone https://github.com/pollyPO1986/agent-relay-kit.git
cd agent-relay-kit
./bootstrap.sh my-app ~/projects/my-app
```

Replace `my-app` with your project's name and `~/projects/my-app` with the path to that project's folder. The script prints in Chinese: a column of lines starting with `🔗 建立` (link created), `📄 建立` (file copied from a template), or `✅ 已就位` (already in place) means the deployment succeeded. You can run the script again safely; if an old file is already at a target location, it is backed up before the link is made. If the last lines warn that `.claude/settings.local.json` is not gitignored, add that path to your project's `.gitignore` (personal settings stay out of the project's version control).

Then add `@~/.claude/personal/my-app.md` as the last line of the `CLAUDE.md` in your project's root (same `my-app` as above; create `CLAUDE.md` if it does not exist). This line makes Claude Code load your personal project settings, and it is skipped silently on a teammate's machine that does not have the file. Without it, `/setup` stops and asks you to add it.

Next, merge `permissions.allow`, `permissions.ask`, and `hooks` from `user-settings-fragment.json` into `~/.claude/settings.json` (keep your existing settings; do not overwrite the whole file). The change takes effect after you restart the Claude Code session. If `~/.claude/settings.json` does not exist yet (a brand-new account), you can create it with `jq 'del(._comment)' user-settings-fragment.json > ~/.claude/settings.json`; if it exists, follow step 4 of the setup guide and ask Claude Code to merge it for you. For setting up a new machine from scratch, verifying the setup, and the version-control modes for personal settings, the full steps are in the [setup and deployment guide (docs/SETUP.md)](docs/SETUP.md).

## Usage

- The first time you open Claude Code in a project, type `/setup` and answer the questions about language, notes structure, and notes location.
- At the start of every new session after that, type `/ko`; once you see the check-in table, you can hand over the work.
- After wrapping up a phase or making large settings changes, type `/audit-workflow` to scan for stale information.
- If you have your own personal settings directory, first point the environment variable `PERSONAL_SETTINGS_DIR` at it, then run `./bootstrap.sh --adopt <project-name> <project-path>` to adopt your existing personal settings.

## Project Structure

```text
rules/                       Cross-project collaboration rules (protocols, rubrics, delegation templates, tooling pitfalls, and more)
skills/                      Slash commands: /ko, /setup, /audit-workflow, and the notes structures notes-lite and notes-topics
agents/                      Custom subagent (code-reviewer: checks a diff item by item against the project's review checklist)
hooks/                       Claude Code hook scripts (task card, handoff snapshot, secret scan, command guard)
templates/                   Templates for personal settings and the handoff file HANDOFF.md
tools/                       Doc reference checker, bilingual README structure check, and monthly usage review
docs/                        Setup guide, design notes, Claude Code mechanics, and a portability guide
bootstrap.sh                 Deploy script
user-settings-fragment.json  Settings fragment to merge into the user-level settings.json
```

## Further Reading

The documents below are written in Traditional Chinese.

- [Setup and deployment guide (docs/SETUP.md)](docs/SETUP.md): the deployment model, the source directory for personal settings, setting up a new machine, which command to run when in daily use, onboarding a new project
- [Design and terms (docs/CONCEPTS.md)](docs/CONCEPTS.md): positioning, file structure, core terms, key points of the current workflow, custom notes profiles, portability
- [Claude Code mechanics (docs/CLAUDE_CODE_MECHANICS.md)](docs/CLAUDE_CODE_MECHANICS.md): when `CLAUDE.md`, skills, subagents, and hooks each load, and how much context they take
- [Rule maintenance (rules/MAINTENANCE_AND_LETTER.md)](rules/MAINTENANCE_AND_LETTER.md): what can be changed freely, what needs a proposal first, and where lessons get written back

## Contributing

You are welcome to fork this and turn it into your own system. It is a personal system, so pull requests are not accepted; Issues are for problem reports only.

## Author

PollyPO-Lee (frontend engineer) | [agent-relay-kit GitHub repo](https://github.com/pollyPO1986/agent-relay-kit)

## License

MIT. See [LICENSE](LICENSE).
