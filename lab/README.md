# Lab Setup - Run This Once After Forking

A GitHub fork copies **code and branches only**. It does not copy issues or pull
requests, so a freshly forked repository has an empty Issues tab and no pull
requests - and Challenge 02 needs both.

The script in this folder recreates them inside your own fork.

There are two ways to run it. **Codespaces is the easier one** - nothing to
install and the GitHub CLI is already signed in.

## Option 1: GitHub Codespaces (recommended)

1. Fork the repository: open `https://github.com/<org>/fabrikam-corp-lab` and
   click **Fork**. Your facilitator will give you the `<org>` name.
2. On **your fork**, click **Code** - **Codespaces** - **Create codespace on main**.
   First start takes a couple of minutes.
3. Set the Codespace up. This repository keeps its Codespaces config in
   `devcontainer/` rather than `.devcontainer/`, and GitHub only auto-detects the
   dotted name - so the Codespace starts from the default image and none of this
   happens on its own:

```bash
pip install --user -r requirements.txt   # install dependencies
python3 seed_data.py                     # create the local database
```

   Then install the **GitHub Copilot** and **GitHub Copilot Chat** extensions
   from the Extensions panel, so Copilot Chat and `@workspace` are available.

4. Create the issues and pull requests:

```bash
bash lab/setup-lab.sh --dry-run   # preview, changes nothing
bash lab/setup-lab.sh             # create everything
```

The GitHub CLI is already signed in inside a Codespace, so there is no
`gh auth login` step and no PowerShell execution policy to work around.

## Option 2: Your Windows lab VM

You need these first:

| Requirement | Check it with | If it is missing |
|---|---|---|
| Git | `git --version` | Install from https://git-scm.com |
| GitHub CLI | `gh --version` | `winget install --id GitHub.cli` then open a new terminal |
| GitHub CLI signed in | `gh auth status` | `gh auth login` - choose GitHub.com, HTTPS, log in with a web browser |

Fork and clone in one command:

```powershell
gh repo fork <org>/fabrikam-corp-lab --clone --fork-name fabrikam-corp-lab
cd fabrikam-corp-lab
```

Then run the PowerShell version from anywhere inside the clone:

```powershell
.\lab\setup-lab.ps1 -DryRun   # preview, creates nothing
.\lab\setup-lab.ps1           # create everything
```

## What You Get

Either script takes about a minute and does exactly the same thing:

- **32 issues** - bugs, performance problems, security findings and feature
  requests, labelled `bug`, `security`, `performance`, `enhancement` and
  `good first issue`
- **5 pull requests**, each with a real code diff, with Copilot code review
  requested on every one

Then open the **Issues** and **Pull requests** tabs of your fork and start
Challenge 02.

## Options

| What it does | Codespaces / bash | Windows / PowerShell |
|---|---|---|
| Everything: labels, 32 issues, 5 PRs | `bash lab/setup-lab.sh` | `.\lab\setup-lab.ps1` |
| The 20 triage issues only | `--issue-set core` | `-IssueSet core` |
| Issues only | `--skip-prs` | `-SkipPullRequests` |
| Pull requests only | `--issue-set none` | `-IssueSet none` |
| Preview, no changes | `--dry-run` | `-DryRun` |

Re-running is safe. Issues that already exist (matched by title) and branches
that already exist on your fork are skipped rather than duplicated.

> **Do not create the pull requests without the issues.** The PR descriptions
> say "Fixes #1", "fixes #14" and "fixes #5", which only resolve if the issues
> exist first. On a fresh fork, run the script with no options - it creates
> issues before pull requests so every reference lands.

## If Something Goes Wrong

**"Your working tree has uncommitted changes"** - the script switches branches,
so it needs a clean tree. Commit or stash your work and re-run.

**"is not a fork"** - you are in a clone of the instructor's repository rather
than your own. Fork it, clone your fork, and run the script there.

**"The GitHub CLI is not signed in"** - run `gh auth login`.

**"could not request Copilot review"** - the pull request was still created. Open
it and use **Reviewers - Copilot - Request review** in the right sidebar. If
Copilot is not listed, your organisation's Copilot code review policy is not
enabled - tell your facilitator.

**Running scripts is blocked** (Windows only) - PowerShell's execution policy is
stopping it. Start it explicitly instead:

```powershell
powershell -ExecutionPolicy Bypass -File .\lab\setup-lab.ps1
```

**"No working Python 3 was found"** (bash only) - the script uses Python to read
the JSON data files. Codespaces has it already; on Windows use the PowerShell
version instead, which needs no Python.

**A patch "does NOT apply"** - your clone rewrote the file line endings. Confirm
`.gitattributes` is present and you are on a clean `main`.

## What Is in This Folder

| File | Purpose |
|---|---|
| `setup-lab.sh` | The setup script for Codespaces, WSL, macOS and Linux |
| `setup-lab.ps1` | The same script for Windows PowerShell |
| `issues.json` | Titles, bodies and labels for the lab issues |
| `pull-requests.json` | Branch names, commit messages and descriptions for the 5 pull requests |
| `patches/*.patch` | The code diff for each pull request, applied with `git apply` |

Nothing in here is part of the Fabrikam application - it exists only to build
the lab environment. You never need to edit these files.
