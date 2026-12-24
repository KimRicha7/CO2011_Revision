# Creates the GitHub repo + GitHub Pages site on first run; pushes updates on later runs.
$RepoName = 'CO2011_Revision'
Set-Location $PSScriptRoot

function Stop-IfFailed($what) {
    if ($LASTEXITCODE -ne 0) { throw "FAILED: $what (see the message above)" }
}
function Update-Path {
    $env:Path = [Environment]::GetEnvironmentVariable('Path','Machine') + ';' + [Environment]::GetEnvironmentVariable('Path','User') + ';' + $env:Path
}

# 1. Tools
foreach ($t in @(@('git','Git.Git'), @('gh','GitHub.cli'))) {
    if (-not (Get-Command $t[0] -ErrorAction SilentlyContinue)) {
        Write-Host "Installing $($t[1]) ..." -ForegroundColor Cyan
        winget install --id $t[1] -e --source winget
        Update-Path
        if (-not (Get-Command $t[0] -ErrorAction SilentlyContinue)) { throw "$($t[0]) not found. Open a new PowerShell window and run this script again." }
    }
}

# 2. Sign in (opens the browser; nothing is typed into this script)
gh auth status --hostname github.com
if ($LASTEXITCODE -ne 0) {
    gh auth login --hostname github.com --git-protocol https --web
    Stop-IfFailed 'GitHub sign-in'
}
gh auth setup-git
Stop-IfFailed 'git credential setup'
$User = gh api user --jq .login
Stop-IfFailed 'reading your GitHub account'
$UserId = gh api user --jq .id

# 3. Commit
if (-not (Test-Path .git)) { git init -b main; Stop-IfFailed 'git init' }
if (-not (git config user.name))  { git config user.name $User }
if (-not (git config user.email)) { git config user.email "$UserId+$User@users.noreply.github.com" }
git add index.html README.md publish.ps1 .nojekyll CheatSheet_A4_CO2011.pdf bg video
git diff --cached --quiet
if ($LASTEXITCODE -ne 0) { git commit -m 'Update CO2011 revision site'; Stop-IfFailed 'git commit' }

# 4. Create the repo or push an update
$HasOrigin = @(git remote) -contains 'origin'
if (-not $HasOrigin) {
    $ok = Read-Host "Create PUBLIC repo $User/$RepoName and publish the site? (y/n)"
    if ($ok -ne 'y') { Write-Host 'Stopped. Nothing was uploaded.'; return }
    gh repo create "$User/$RepoName" --public --source . --remote origin --description 'CO2011 Mathematical Modeling - final exam revision'
    Stop-IfFailed 'creating the repo'
}
git config http.postBuffer 524288000   # the videos make the first push about 85 MB
git push -u origin main
Stop-IfFailed 'git push'

# 5. GitHub Pages (branch main, root)
$Slug = gh repo view --json nameWithOwner --jq .nameWithOwner
Stop-IfFailed 'reading the repo'
$Pages = gh api "repos/$Slug/pages" --jq .html_url 2>$null
if ($LASTEXITCODE -ne 0) {
    $Pages = gh api -X POST "repos/$Slug/pages" -f 'source[branch]=main' -f 'source[path]=/' --jq .html_url
    Stop-IfFailed 'turning on GitHub Pages'
}
Write-Host ''
Write-Host "Repo:  https://github.com/$Slug" -ForegroundColor Green
Write-Host "Site:  $Pages  (first build takes 1-2 minutes)" -ForegroundColor Green
