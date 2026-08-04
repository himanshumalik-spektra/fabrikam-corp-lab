<#
.SYNOPSIS
    Seeds this fork of the Fabrikam Corp lab repository with the issues and pull
    requests used in Challenge 02.

.DESCRIPTION
    A GitHub fork copies code and branches only - it never copies issues or pull
    requests. This script recreates them inside your own fork so the Issues and
    Pull requests tabs look exactly like the instructor's repository.

    It performs three steps:
      1. Creates the labels used by the issue list.
      2. Creates the lab issues (32 by default, or 20 with -IssueSet core).
      3. Creates 5 branches from pre-built patches, pushes them, opens a pull
         request for each one, and asks Copilot to review it.

    Issues are created before pull requests so that the "Fixes #1" style
    references in the pull request descriptions point at the right issues.

    Safe to re-run: issues that already exist (matched by title) and branches
    that already exist on the remote are skipped.

.PARAMETER IssueSet
    all  - 32 issues: the 20 triage issues plus 12 that point at specific
           one-line bugs in pricing.py, inventory.py and utils.py (default).
    core - the 20 triage issues only.
    none - skip issue creation entirely.

.PARAMETER SkipPullRequests
    Create the issues but not the branches or pull requests.

.PARAMETER DryRun
    Print exactly what would be created and verify that all five patches apply
    cleanly. Makes no changes locally or on GitHub, and does not need the
    GitHub CLI.

.PARAMETER AllowUpstream
    Permit running against a repository that is not a fork. Only for the
    facilitator seeding the original repository.

.EXAMPLE
    .\.lab\setup-lab.ps1 -DryRun
    Preview everything without changing anything.

.EXAMPLE
    .\.lab\setup-lab.ps1
    Full setup: labels, 32 issues, 5 pull requests with Copilot review requested.

.NOTES
    Requires: git, and the GitHub CLI (https://cli.github.com) authenticated
    with 'gh auth login'. Run from anywhere inside your clone.
#>
[CmdletBinding()]
param(
    [ValidateSet('all', 'core', 'none')]
    [string]$IssueSet = 'all',
    [switch]$SkipPullRequests,
    [switch]$DryRun,
    [switch]$AllowUpstream
)

$ErrorActionPreference = 'Stop'

$LabDir = $PSScriptRoot
$RepoRoot = Split-Path -Parent $LabDir
$PatchDir = Join-Path $LabDir 'patches'

# ---------------------------------------------------------------------------
# Output helpers
# ---------------------------------------------------------------------------

function Write-Step {
    param([string]$Message)
    Write-Host ''
    Write-Host "==> $Message" -ForegroundColor Cyan
}

function Write-Ok {
    param([string]$Message)
    Write-Host "    [ok]   $Message" -ForegroundColor Green
}

function Write-Skip {
    param([string]$Message)
    Write-Host "    [skip] $Message" -ForegroundColor DarkGray
}

function Write-Warn {
    param([string]$Message)
    Write-Host "    [warn] $Message" -ForegroundColor Yellow
}

function Write-Detail {
    param([string]$Message)
    Write-Host "           $Message" -ForegroundColor DarkGray
}

# ---------------------------------------------------------------------------
# Process helpers
# ---------------------------------------------------------------------------

function Invoke-Git {
    param(
        [Parameter(Mandatory = $true)][string[]]$GitArgs,
        [switch]$IgnoreFailure
    )
    $allArgs = @('-C', $RepoRoot) + $GitArgs
    $output = & git @allArgs
    if ($LASTEXITCODE -ne 0) {
        if ($IgnoreFailure) { return $null }
        throw "git $($GitArgs -join ' ') failed (exit $LASTEXITCODE)"
    }
    return $output
}

function Invoke-Gh {
    param(
        [Parameter(Mandatory = $true)][string[]]$GhArgs,
        [switch]$IgnoreFailure
    )
    Push-Location $RepoRoot
    try {
        $output = & gh @GhArgs
        if ($LASTEXITCODE -ne 0) {
            if ($IgnoreFailure) { return $null }
            throw "gh $($GhArgs -join ' ') failed (exit $LASTEXITCODE)"
        }
        return $output
    }
    finally {
        Pop-Location
    }
}

function New-BodyFile {
    <#  Writes text to a temp UTF-8 file with no BOM.
        Bodies are passed to gh with --body-file so that quotes, apostrophes and
        newlines survive PowerShell's native argument handling intact. #>
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Text)
    $path = [System.IO.Path]::GetTempFileName()
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($path, $Text, $utf8NoBom)
    return $path
}

# ---------------------------------------------------------------------------
# Preflight
# ---------------------------------------------------------------------------

Write-Host ''
Write-Host 'Fabrikam Corp lab repository - Challenge 02 setup' -ForegroundColor White
Write-Host '-------------------------------------------------' -ForegroundColor White
if ($DryRun) {
    Write-Host 'DRY RUN - nothing will be created' -ForegroundColor Yellow
}

Write-Step 'Checking prerequisites'

if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    throw 'git was not found on PATH. Install Git from https://git-scm.com and re-run.'
}
Write-Ok 'git found'

$topLevel = Invoke-Git -GitArgs @('rev-parse', '--show-toplevel')
if (-not $topLevel) {
    throw "$RepoRoot is not inside a git repository. Clone your fork first, then run this script from the clone."
}
Write-Ok "repository root: $RepoRoot"

$dirty = Invoke-Git -GitArgs @('status', '--porcelain')
if ($dirty) {
    Write-Host ''
    Write-Host ($dirty -join [Environment]::NewLine) -ForegroundColor DarkGray
    throw 'Your working tree has uncommitted changes. Commit or stash them, then re-run - the script needs to switch branches.'
}
Write-Ok 'working tree is clean'

$issuesPath = Join-Path $LabDir 'issues.json'
$prPath = Join-Path $LabDir 'pull-requests.json'
foreach ($required in @($issuesPath, $prPath, $PatchDir)) {
    if (-not (Test-Path $required)) {
        throw "Missing lab data: $required. Re-clone your fork to restore the .lab folder."
    }
}
$issueData = Get-Content -Raw -Encoding UTF8 $issuesPath | ConvertFrom-Json
$prData = Get-Content -Raw -Encoding UTF8 $prPath | ConvertFrom-Json
Write-Ok 'lab data loaded'

$repoFullName = $null
$baseBranch = 'main'

if ($DryRun) {
    $currentBranch = Invoke-Git -GitArgs @('rev-parse', '--abbrev-ref', 'HEAD')
    $baseBranch = $currentBranch
    Write-Skip "GitHub CLI checks skipped (dry run). Base branch assumed to be '$baseBranch'."
}
else {
    if (-not (Get-Command gh -ErrorAction SilentlyContinue)) {
        Write-Host ''
        Write-Host '    The GitHub CLI (gh) is required to create issues and pull requests.' -ForegroundColor Yellow
        Write-Host '    Install it with:  winget install --id GitHub.cli' -ForegroundColor Yellow
        Write-Host '    Then run:         gh auth login' -ForegroundColor Yellow
        Write-Host '    Open a new terminal after installing so PATH refreshes.' -ForegroundColor Yellow
        throw 'gh not found on PATH.'
    }
    Write-Ok 'gh found'

    $null = Invoke-Gh -GhArgs @('auth', 'status') -IgnoreFailure
    if ($LASTEXITCODE -ne 0) {
        throw "The GitHub CLI is not signed in. Run 'gh auth login' (choose GitHub.com, HTTPS, log in with a web browser) and re-run this script."
    }
    Write-Ok 'gh is authenticated'

    $viewJson = Invoke-Gh -GhArgs @('repo', 'view', '--json', 'nameWithOwner,isFork,defaultBranchRef')
    $view = $viewJson | ConvertFrom-Json
    $repoFullName = $view.nameWithOwner
    if ($view.defaultBranchRef -and $view.defaultBranchRef.name) {
        $baseBranch = $view.defaultBranchRef.name
    }

    if (-not $view.isFork -and -not $AllowUpstream) {
        Write-Host ''
        Write-Host "    '$repoFullName' is not a fork." -ForegroundColor Yellow
        Write-Host '    You are most likely in a clone of the instructor repository rather than' -ForegroundColor Yellow
        Write-Host '    your own fork. Fork it first, clone the fork, and run this script there.' -ForegroundColor Yellow
        Write-Host '    If you are the facilitator seeding the original repository, re-run with' -ForegroundColor Yellow
        Write-Host '    -AllowUpstream.' -ForegroundColor Yellow
        throw 'Refusing to create issues and pull requests in a non-fork repository.'
    }
    Write-Ok "target repository: $repoFullName (base branch '$baseBranch')"
}

# ---------------------------------------------------------------------------
# Step 1 and 2: labels and issues
# ---------------------------------------------------------------------------

$issuesToCreate = @()
if ($IssueSet -ne 'none') {
    $issuesToCreate = @($issueData.issues | Where-Object {
        if ($IssueSet -eq 'all') { $true } else { $_.set -eq 'core' }
    })
}

$issuesCreated = 0
$issuesSkipped = 0

if ($IssueSet -eq 'none') {
    Write-Step 'Issues'
    Write-Skip 'issue creation skipped (-IssueSet none)'
}
elseif ($DryRun) {
    Write-Step "Issues - would create $($issuesToCreate.Count)"
    $index = 1
    foreach ($issue in $issuesToCreate) {
        Write-Host ("    #{0,-3} [{1}] {2}" -f $index, ($issue.labels -join ', '), $issue.title)
        $index++
    }
}
else {
    Write-Step 'Creating labels'
    foreach ($label in $issueData.labels) {
        $labelArgs = @(
            'label', 'create', $label.name,
            '--repo', $repoFullName,
            '--color', $label.color,
            '--description', $label.description,
            '--force'
        )
        $null = Invoke-Gh -GhArgs $labelArgs -IgnoreFailure
        if ($LASTEXITCODE -eq 0) {
            Write-Ok $label.name
        }
        else {
            Write-Warn "could not create label '$($label.name)' - issues will still be created"
        }
    }

    Write-Step "Creating $($issuesToCreate.Count) issues"
    $existingTitles = @()
    $existing = Invoke-Gh -GhArgs @(
        'issue', 'list', '--repo', $repoFullName, '--state', 'all',
        '--limit', '200', '--json', 'title', '--jq', '.[].title'
    ) -IgnoreFailure
    if ($existing) {
        $existingTitles = @($existing)
    }

    foreach ($issue in $issuesToCreate) {
        if ($existingTitles -contains $issue.title) {
            Write-Skip "already exists: $($issue.title)"
            $issuesSkipped++
            continue
        }

        $bodyFile = New-BodyFile -Text $issue.body
        try {
            $createArgs = @(
                'issue', 'create',
                '--repo', $repoFullName,
                '--title', $issue.title,
                '--body-file', $bodyFile
            )
            foreach ($label in $issue.labels) {
                $createArgs += @('--label', $label)
            }
            $url = Invoke-Gh -GhArgs $createArgs
            $issuesCreated++
            Write-Ok ("{0}  {1}" -f ($url | Select-Object -Last 1), $issue.title)
        }
        finally {
            Remove-Item $bodyFile -Force -ErrorAction SilentlyContinue
        }
    }
}

# ---------------------------------------------------------------------------
# Step 3: branches and pull requests
# ---------------------------------------------------------------------------

$prsCreated = @()
$prsSkipped = 0

if ($SkipPullRequests) {
    Write-Step 'Pull requests'
    Write-Skip 'pull request creation skipped (-SkipPullRequests)'
}
elseif ($DryRun) {
    Write-Step "Pull requests - would create $($prData.pullRequests.Count)"
    foreach ($pr in $prData.pullRequests) {
        $patchPath = Join-Path $PatchDir $pr.patch
        if (-not (Test-Path $patchPath)) {
            Write-Warn "patch missing: $($pr.patch)"
            continue
        }
        $null = Invoke-Git -GitArgs @('apply', '--check', $patchPath) -IgnoreFailure
        if ($LASTEXITCODE -eq 0) {
            Write-Ok "$($pr.branch) - patch applies cleanly"
        }
        else {
            Write-Warn "$($pr.branch) - patch does NOT apply to '$baseBranch'. Are you on the base branch with no local edits?"
        }
        Write-Detail $pr.title
    }
}
else {
    Write-Step 'Creating branches and pull requests'

    # Commit identity: fall back to the signed-in GitHub account.
    $userEmail = Invoke-Git -GitArgs @('config', 'user.email') -IgnoreFailure
    if (-not $userEmail) {
        $login = Invoke-Gh -GhArgs @('api', 'user', '--jq', '.login')
        $login = ($login | Select-Object -Last 1)
        $null = Invoke-Git -GitArgs @('config', 'user.name', $login)
        $null = Invoke-Git -GitArgs @('config', 'user.email', "$login@users.noreply.github.com")
        Write-Ok "set local git identity to $login"
    }

    $startBranch = Invoke-Git -GitArgs @('rev-parse', '--abbrev-ref', 'HEAD')
    $remoteHeads = Invoke-Git -GitArgs @('ls-remote', '--heads', 'origin') -IgnoreFailure

    try {
        foreach ($pr in $prData.pullRequests) {
            $branch = $pr.branch
            $patchPath = Join-Path $PatchDir $pr.patch

            if ($remoteHeads -and ($remoteHeads -match "refs/heads/$([regex]::Escape($branch))$")) {
                Write-Skip "branch already on remote: $branch"
                $prsSkipped++
                continue
            }
            if (-not (Test-Path $patchPath)) {
                Write-Warn "patch missing, skipping $branch"
                continue
            }

            $null = Invoke-Git -GitArgs @('checkout', '-q', '-B', $branch, $baseBranch)
            $null = Invoke-Git -GitArgs @('apply', '--whitespace=nowarn', $patchPath)
            $null = Invoke-Git -GitArgs @('add', '-A')
            $null = Invoke-Git -GitArgs @('commit', '-q', '-m', $pr.commit)
            $null = Invoke-Git -GitArgs @('push', '-q', '-u', 'origin', $branch)
            Write-Ok "pushed $branch"

            $bodyFile = New-BodyFile -Text $pr.body
            try {
                $prUrl = Invoke-Gh -GhArgs @(
                    'pr', 'create',
                    '--repo', $repoFullName,
                    '--base', $baseBranch,
                    '--head', $branch,
                    '--title', $pr.title,
                    '--body-file', $bodyFile
                )
                $prUrl = ($prUrl | Select-Object -Last 1)
            }
            finally {
                Remove-Item $bodyFile -Force -ErrorAction SilentlyContinue
            }
            Write-Ok "opened $prUrl"
            $prsCreated += $prUrl

            # Ask Copilot for a code review. Availability depends on the org's
            # Copilot policy, so a failure here is a warning, not an error.
            $prNumber = ($prUrl -split '/')[-1]
            $null = Invoke-Gh -GhArgs @(
                'api', "repos/$repoFullName/pulls/$prNumber/requested_reviewers",
                '-X', 'POST',
                '-f', 'reviewers[]=copilot-pull-request-reviewer[bot]'
            ) -IgnoreFailure
            if ($LASTEXITCODE -eq 0) {
                Write-Ok "Copilot code review requested on PR #$prNumber"
            }
            else {
                Write-Warn "could not request Copilot review on PR #$prNumber automatically"
                Write-Detail 'Open the PR, then Reviewers (right sidebar) - Copilot - Request review.'
            }
        }
    }
    finally {
        $null = Invoke-Git -GitArgs @('checkout', '-q', $startBranch) -IgnoreFailure
    }
}

# ---------------------------------------------------------------------------
# Summary
# ---------------------------------------------------------------------------

Write-Step 'Summary'

if ($DryRun) {
    Write-Host '    Dry run complete. Nothing was created.'
    Write-Host '    Re-run without -DryRun to apply.'
}
else {
    Write-Host "    Issues created: $issuesCreated (skipped as already present: $issuesSkipped)"
    Write-Host "    Pull requests created: $($prsCreated.Count) (skipped as already present: $prsSkipped)"
    Write-Host ''
    Write-Host "    Issues:        https://github.com/$repoFullName/issues"
    Write-Host "    Pull requests: https://github.com/$repoFullName/pulls"
    Write-Host ''
    Write-Host '    Copilot code review takes 1-3 minutes to post. Reload the pull request'
    Write-Host '    page if you do not see it immediately.'
    Write-Host ''
    Write-Host '    You are ready for Challenge 02.' -ForegroundColor Green
}
Write-Host ''
