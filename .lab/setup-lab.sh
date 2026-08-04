#!/usr/bin/env bash
#
# Seeds this fork of the Fabrikam Corp lab repository with the issues and pull
# requests used in Challenge 02.
#
# A GitHub fork copies code and branches only - it never copies issues or pull
# requests. This script recreates them inside your own fork.
#
# This is the bash equivalent of setup-lab.ps1. Use it in a GitHub Codespace, in
# WSL, or on macOS/Linux. Both scripts do exactly the same thing.
#
# Usage:
#   ./.lab/setup-lab.sh --dry-run          Preview everything, change nothing
#   ./.lab/setup-lab.sh                    Labels + 32 issues + 5 pull requests
#   ./.lab/setup-lab.sh --issue-set core   The 20 triage issues only
#   ./.lab/setup-lab.sh --issue-set none   Pull requests only
#   ./.lab/setup-lab.sh --skip-prs         Issues only
#   ./.lab/setup-lab.sh --allow-upstream   Permit running on a non-fork
#
# Requires: git, python3, and the GitHub CLI (gh). In a Codespace all three are
# already installed and gh is already signed in.

set -euo pipefail

ISSUE_SET="all"
SKIP_PRS=0
DRY_RUN=0
ALLOW_UPSTREAM=0

while [ $# -gt 0 ]; do
    case "$1" in
        --issue-set)
            ISSUE_SET="${2:-}"
            shift 2
            ;;
        --skip-prs)       SKIP_PRS=1; shift ;;
        --dry-run)        DRY_RUN=1; shift ;;
        --allow-upstream) ALLOW_UPSTREAM=1; shift ;;
        -h|--help)
            sed -n '3,26p' "$0" | sed 's/^# \{0,1\}//'
            exit 0
            ;;
        *)
            echo "Unknown option: $1" >&2
            echo "Run with --help for usage." >&2
            exit 2
            ;;
    esac
done

case "$ISSUE_SET" in
    all|core|none) ;;
    *) echo "--issue-set must be one of: all, core, none" >&2; exit 2 ;;
esac

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(dirname -- "$SCRIPT_DIR")"
PATCH_DIR="$SCRIPT_DIR/patches"
ISSUES_JSON="$SCRIPT_DIR/issues.json"
PRS_JSON="$SCRIPT_DIR/pull-requests.json"

if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
    C_CYAN=$'\033[36m'; C_GREEN=$'\033[32m'; C_YELLOW=$'\033[33m'
    C_GREY=$'\033[90m'; C_RESET=$'\033[0m'
else
    C_CYAN=""; C_GREEN=""; C_YELLOW=""; C_GREY=""; C_RESET=""
fi

step() { printf '\n%s==> %s%s\n' "$C_CYAN" "$1" "$C_RESET"; }
ok()   { printf '    %s[ok]   %s%s\n' "$C_GREEN" "$1" "$C_RESET"; }
skip() { printf '    %s[skip] %s%s\n' "$C_GREY" "$1" "$C_RESET"; }
warn() { printf '    %s[warn] %s%s\n' "$C_YELLOW" "$1" "$C_RESET"; }
detail() { printf '           %s%s%s\n' "$C_GREY" "$1" "$C_RESET"; }
die()  { printf '\n%sError: %s%s\n\n' "$C_YELLOW" "$1" "$C_RESET" >&2; exit 1; }

TMPDIR_LAB="$(mktemp -d)"
cleanup() { rm -rf "$TMPDIR_LAB"; }
trap cleanup EXIT

# ---------------------------------------------------------------------------
# JSON helpers - python3 writes each body to a file and emits a tab-separated
# manifest, so multi-line bodies never have to survive shell quoting.
# ---------------------------------------------------------------------------

PY_BIN=""
find_python() {
    # Probe by executing, not just by presence on PATH: on Windows, python3 can
    # be a Microsoft Store stub that resolves but fails to run.
    local candidate
    for candidate in python3 python; do
        if command -v "$candidate" >/dev/null 2>&1 \
           && "$candidate" -c 'import json,sys' >/dev/null 2>&1; then
            PY_BIN="$candidate"
            return 0
        fi
    done
    return 1
}

read_labels() {
    "$PY_BIN" - "$ISSUES_JSON" <<'PY'
import json, sys
data = json.load(open(sys.argv[1], encoding='utf-8'))
for label in data['labels']:
    print('\t'.join([label['name'], label['color'], label['description']]))
PY
}

read_issues() {
    "$PY_BIN" - "$ISSUES_JSON" "$TMPDIR_LAB" "$ISSUE_SET" <<'PY'
import json, os, sys
path, tmp, issue_set = sys.argv[1], sys.argv[2], sys.argv[3]
data = json.load(open(path, encoding='utf-8'))
n = 0
for issue in data['issues']:
    if issue_set == 'core' and issue['set'] != 'core':
        continue
    n += 1
    body_path = os.path.join(tmp, 'issue-%03d.md' % n)
    with open(body_path, 'w', encoding='utf-8') as fh:
        fh.write(issue['body'])
    print('\t'.join([issue['title'], ','.join(issue['labels']), body_path]))
PY
}

read_prs() {
    "$PY_BIN" - "$PRS_JSON" "$TMPDIR_LAB" <<'PY'
import json, os, sys
path, tmp = sys.argv[1], sys.argv[2]
data = json.load(open(path, encoding='utf-8'))
for n, pr in enumerate(data['pullRequests'], 1):
    body_path = os.path.join(tmp, 'pr-%03d.md' % n)
    with open(body_path, 'w', encoding='utf-8') as fh:
        fh.write(pr['body'])
    print('\t'.join([pr['branch'], pr['patch'], pr['commit'], pr['title'], body_path]))
PY
}

# ---------------------------------------------------------------------------
# Preflight
# ---------------------------------------------------------------------------

printf '\nFabrikam Corp lab repository - Challenge 02 setup\n'
printf -- '-------------------------------------------------\n'
if [ "$DRY_RUN" -eq 1 ]; then
    printf '%sDRY RUN - nothing will be created%s\n' "$C_YELLOW" "$C_RESET"
fi

step "Checking prerequisites"

command -v git >/dev/null 2>&1 || die "git was not found on PATH."
ok "git found"

find_python || die "No working Python 3 was found. Install Python 3 (it reads the lab data files) and re-run. In a Codespace it is already present."
ok "python found ($PY_BIN)"

git -C "$REPO_ROOT" rev-parse --show-toplevel >/dev/null 2>&1 \
    || die "$REPO_ROOT is not inside a git repository. Clone your fork first, then run this script from the clone."
ok "repository root: $REPO_ROOT"

if [ -n "$(git -C "$REPO_ROOT" status --porcelain)" ]; then
    git -C "$REPO_ROOT" status --short
    die "Your working tree has uncommitted changes. Commit or stash them, then re-run - the script needs to switch branches."
fi
ok "working tree is clean"

for required in "$ISSUES_JSON" "$PRS_JSON" "$PATCH_DIR"; do
    [ -e "$required" ] || die "Missing lab data: $required. Re-clone your fork to restore the .lab folder."
done
ok "lab data loaded"

REPO_FULL_NAME=""
BASE_BRANCH="main"

if [ "$DRY_RUN" -eq 1 ]; then
    BASE_BRANCH="$(git -C "$REPO_ROOT" rev-parse --abbrev-ref HEAD)"
    skip "GitHub CLI checks skipped (dry run). Base branch assumed to be '$BASE_BRANCH'."
else
    if ! command -v gh >/dev/null 2>&1; then
        printf '\n    The GitHub CLI (gh) is required to create issues and pull requests.\n'
        printf '    Install it from https://cli.github.com, then run: gh auth login\n'
        die "gh not found on PATH."
    fi
    ok "gh found"

    if ! gh auth status >/dev/null 2>&1; then
        die "The GitHub CLI is not signed in. Run 'gh auth login' and re-run this script."
    fi
    ok "gh is authenticated"

    cd "$REPO_ROOT"
    REPO_FULL_NAME="$(gh repo view --json nameWithOwner --jq .nameWithOwner)"
    IS_FORK="$(gh repo view --json isFork --jq .isFork)"
    DETECTED_BASE="$(gh repo view --json defaultBranchRef --jq .defaultBranchRef.name)"
    if [ -n "$DETECTED_BASE" ]; then
        BASE_BRANCH="$DETECTED_BASE"
    fi

    if [ "$IS_FORK" != "true" ] && [ "$ALLOW_UPSTREAM" -eq 0 ]; then
        printf '\n    %s is not a fork.\n' "$REPO_FULL_NAME"
        printf '    You are most likely in a clone of the instructor repository rather than\n'
        printf '    your own fork. Fork it, clone the fork, and run this script there.\n'
        printf '    Facilitators seeding the original repository: re-run with --allow-upstream.\n'
        die "Refusing to create issues and pull requests in a non-fork repository."
    fi
    ok "target repository: $REPO_FULL_NAME (base branch '$BASE_BRANCH')"
fi

# ---------------------------------------------------------------------------
# Labels and issues
# ---------------------------------------------------------------------------

ISSUES_CREATED=0
ISSUES_SKIPPED=0

if [ "$ISSUE_SET" = "none" ]; then
    step "Issues"
    skip "issue creation skipped (--issue-set none)"
elif [ "$DRY_RUN" -eq 1 ]; then
    ISSUE_COUNT="$(read_issues | wc -l | tr -d ' ')"
    step "Issues - would create $ISSUE_COUNT"
    n=1
    while IFS=$'\t' read -r title labels _body; do
        printf '    #%-3s [%s] %s\n' "$n" "$labels" "$title"
        n=$((n + 1))
    done < <(read_issues)
else
    step "Creating labels"
    while IFS=$'\t' read -r name color description; do
        if gh label create "$name" --repo "$REPO_FULL_NAME" --color "$color" \
               --description "$description" --force >/dev/null 2>&1; then
            ok "$name"
        else
            warn "could not create label '$name' - issues will still be created"
        fi
    done < <(read_labels)

    ISSUE_COUNT="$(read_issues | wc -l | tr -d ' ')"
    step "Creating $ISSUE_COUNT issues"

    EXISTING_TITLES="$TMPDIR_LAB/existing-titles.txt"
    gh issue list --repo "$REPO_FULL_NAME" --state all --limit 200 \
        --json title --jq '.[].title' > "$EXISTING_TITLES" 2>/dev/null || : > "$EXISTING_TITLES"

    while IFS=$'\t' read -r title labels body_file; do
        if grep -Fxq "$title" "$EXISTING_TITLES"; then
            skip "already exists: $title"
            ISSUES_SKIPPED=$((ISSUES_SKIPPED + 1))
            continue
        fi

        label_args=()
        IFS=',' read -ra label_list <<< "$labels"
        for label in "${label_list[@]}"; do
            label_args+=(--label "$label")
        done

        url="$(gh issue create --repo "$REPO_FULL_NAME" --title "$title" \
                   --body-file "$body_file" "${label_args[@]}")"
        ISSUES_CREATED=$((ISSUES_CREATED + 1))
        ok "$url  $title"
    done < <(read_issues)
fi

# ---------------------------------------------------------------------------
# Branches and pull requests
# ---------------------------------------------------------------------------

PRS_CREATED=0
PRS_SKIPPED=0

if [ "$SKIP_PRS" -eq 1 ]; then
    step "Pull requests"
    skip "pull request creation skipped (--skip-prs)"
elif [ "$DRY_RUN" -eq 1 ]; then
    PR_COUNT="$(read_prs | wc -l | tr -d ' ')"
    step "Pull requests - would create $PR_COUNT"
    while IFS=$'\t' read -r branch patch _commit title _body; do
        patch_path="$PATCH_DIR/$patch"
        if [ ! -f "$patch_path" ]; then
            warn "patch missing: $patch"
            continue
        fi
        if git -C "$REPO_ROOT" apply --check "$patch_path" >/dev/null 2>&1; then
            ok "$branch - patch applies cleanly"
        else
            warn "$branch - patch does NOT apply to '$BASE_BRANCH'. Are you on the base branch with no local edits?"
        fi
        detail "$title"
    done < <(read_prs)
else
    step "Creating branches and pull requests"

    if [ -z "$(git -C "$REPO_ROOT" config user.email || true)" ]; then
        login="$(gh api user --jq .login)"
        git -C "$REPO_ROOT" config user.name "$login"
        git -C "$REPO_ROOT" config user.email "$login@users.noreply.github.com"
        ok "set local git identity to $login"
    fi

    START_BRANCH="$(git -C "$REPO_ROOT" rev-parse --abbrev-ref HEAD)"
    REMOTE_HEADS="$TMPDIR_LAB/remote-heads.txt"
    git -C "$REPO_ROOT" ls-remote --heads origin > "$REMOTE_HEADS" 2>/dev/null || : > "$REMOTE_HEADS"

    restore_branch() { git -C "$REPO_ROOT" checkout -q "$START_BRANCH" 2>/dev/null || true; }
    trap 'restore_branch; cleanup' EXIT

    while IFS=$'\t' read -r branch patch commit title body_file; do
        patch_path="$PATCH_DIR/$patch"

        if grep -q "refs/heads/${branch}\$" "$REMOTE_HEADS"; then
            skip "branch already on remote: $branch"
            PRS_SKIPPED=$((PRS_SKIPPED + 1))
            continue
        fi
        if [ ! -f "$patch_path" ]; then
            warn "patch missing, skipping $branch"
            continue
        fi

        git -C "$REPO_ROOT" checkout -q -B "$branch" "$BASE_BRANCH"
        git -C "$REPO_ROOT" apply --whitespace=nowarn "$patch_path"
        git -C "$REPO_ROOT" add -A
        git -C "$REPO_ROOT" commit -q -m "$commit"
        git -C "$REPO_ROOT" push -q -u origin "$branch"
        ok "pushed $branch"

        pr_url="$(gh pr create --repo "$REPO_FULL_NAME" --base "$BASE_BRANCH" \
                      --head "$branch" --title "$title" --body-file "$body_file")"
        ok "opened $pr_url"
        PRS_CREATED=$((PRS_CREATED + 1))

        # Ask Copilot for a code review. Availability depends on the org's
        # Copilot policy, so a failure here is a warning, not an error.
        pr_number="${pr_url##*/}"
        if gh api "repos/$REPO_FULL_NAME/pulls/$pr_number/requested_reviewers" \
               -X POST -f 'reviewers[]=copilot-pull-request-reviewer[bot]' >/dev/null 2>&1; then
            ok "Copilot code review requested on PR #$pr_number"
        else
            warn "could not request Copilot review on PR #$pr_number automatically"
            detail "Open the PR, then Reviewers (right sidebar) - Copilot - Request review."
        fi
    done < <(read_prs)

    restore_branch
fi

# ---------------------------------------------------------------------------
# Summary
# ---------------------------------------------------------------------------

step "Summary"

if [ "$DRY_RUN" -eq 1 ]; then
    printf '    Dry run complete. Nothing was created.\n'
    printf '    Re-run without --dry-run to apply.\n'
else
    printf '    Issues created: %s (skipped as already present: %s)\n' "$ISSUES_CREATED" "$ISSUES_SKIPPED"
    printf '    Pull requests created: %s (skipped as already present: %s)\n' "$PRS_CREATED" "$PRS_SKIPPED"
    printf '\n'
    printf '    Issues:        https://github.com/%s/issues\n' "$REPO_FULL_NAME"
    printf '    Pull requests: https://github.com/%s/pulls\n' "$REPO_FULL_NAME"
    printf '\n'
    printf '    Copilot code review takes 1-3 minutes to post. Reload the pull request\n'
    printf '    page if you do not see it immediately.\n'
    printf '\n'
    printf '    %sYou are ready for Challenge 02.%s\n' "$C_GREEN" "$C_RESET"
fi
printf '\n'
