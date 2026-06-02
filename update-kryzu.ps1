# =====================================================================
# update-kryzu.ps1
# ---------------------------------------------------------------------
# Mirrors Obsidian vault -> kryzu-net/content/ with filtering AND
# YAML-frontmatter normalization, then rebuilds Quartz site.
#
# Filter rules:
#   EXCLUDES any folder/file whose name starts with "_" or "."
#   EXCLUDES explicitly: inbox (lowercase), CLAUDE.md, README*.md,
#                        *.canvas, *.base
#   INCLUDES everything else.
#
# YAML normalization (applied per-file during copy):
#   1. Split glued keys: "key1: value key2:" -> two lines.
#   2. Quote title/description/subtitle/summary if they contain
#      an unquoted colon.
#   3. Convert inline `related: [[A]], [[B]]` (and similar fields with
#      wikilinks) into multi-line YAML list with quoted wikilinks.
#
# Source files in vault are NOT modified. Only the copy in content/
# is normalized.
#
# Usage:
#   cd C:\Users\User\kryzu-net
#   .\update-kryzu.ps1                # normal: sync + build
#   .\update-kryzu.ps1 -DryRun        # preview, no changes
#   .\update-kryzu.ps1 -NoBuild       # sync only
#   .\update-kryzu.ps1 -Verbose       # detailed log
#
# After completion: upload C:\Users\User\kryzu-net\public\ via FileZilla
# to public_html/ on server (Overwrite if source newer).
# =====================================================================

param(
    [switch]$DryRun,
    [switch]$NoBuild,
    [switch]$Verbose
)

$ErrorActionPreference = "Stop"

# --- CONFIG ----------------------------------------------------------
$vault   = "C:\Users\User\obsidian-vault\Obsidian Vault"
$kryzu   = "C:\Users\User\kryzu-net"
$content = Join-Path $kryzu "content"

$explicitExcludeDirs  = @("inbox", "Obsidian_vault_gotoviy")
$explicitExcludeFiles = @("CLAUDE.md", "README.md", "README_*.md")
$excludeExtensions    = @(".canvas", ".base", ".ps1", ".sh", ".bat")
$preserveInContent    = @("index.md", "note.md", ".gitkeep", ".gitignore",
                          "about.md", "contacts.md", "privacy.md", "terms.md")

# --- HELPERS ---------------------------------------------------------
function Log($msg, $color = "White") {
    Write-Host $msg -ForegroundColor $color
}

function Should-ExcludeSegment($seg) {
    if ([string]::IsNullOrEmpty($seg)) { return $false }
    if ($seg.StartsWith("_") -or $seg.StartsWith(".")) { return $true }
    if ($explicitExcludeDirs -contains $seg) { return $true }
    return $false
}

function Should-ExcludeFile($filename) {
    foreach ($pat in $explicitExcludeFiles) {
        if ($filename -like $pat) { return $true }
    }
    foreach ($ext in $excludeExtensions) {
        if ($filename.ToLower().EndsWith($ext)) { return $true }
    }
    return $false
}

function Should-ExcludePath($absPath, $rootPath) {
    $rel = $absPath.Substring($rootPath.Length).TrimStart('\').TrimStart('/')
    if ($rel.Length -eq 0) { return $false }
    $segments = $rel -split '[\\/]'
    if ($segments.Length -gt 1) {
        for ($i = 0; $i -lt $segments.Length - 1; $i++) {
            if (Should-ExcludeSegment $segments[$i]) { return $true }
        }
    }
    $last = $segments[-1]
    if (Should-ExcludeSegment $last) { return $true }
    if (Should-ExcludeFile $last) { return $true }
    return $false
}

# --- YAML NORMALIZER ------------------------------------------------
function Normalize-Yaml($text) {
    if ([string]::IsNullOrEmpty($text)) { return $text }

    # 0. Fix orphan opening --- (frontmatter opens but never closes).
    #    Insert closing --- right after opening, making frontmatter empty.
    $openMatch = [regex]::Match($text, '^---\s*\r?\n')
    if ($openMatch.Success) {
        $remaining = $text.Substring($openMatch.Length)
        $closeMatch = [regex]::Match($remaining, '(?m)^---\s*$')
        if (-not $closeMatch.Success) {
            $text = "---`r`n---`r`n" + $remaining
        }
    }

    $fm = [regex]::Match($text, '(?s)^---\r?\n(.*?)\r?\n---')
    if (-not $fm.Success) { return $text }

    $fmText = $fm.Groups[1].Value
    $fmFull = $fm.Value
    $newFm = $fmText

    # 1. Quote title/description/subtitle/summary with unquoted colon
    #    (must run BEFORE glued-keys split, so its colons don't get split as fake keys)
    $newFm = [regex]::Replace($newFm, '(?m)^(title|description|subtitle|summary):\s+([^"''\[\r\n].*:.*)$', {
        param($m)
        $key = $m.Groups[1].Value
        $val = $m.Groups[2].Value.TrimEnd()
        $escaped = $val -replace '"','\"'
        "${key}: `"$escaped`""
    })

    # 2. Split glued keys: "value identifier:" -> "value\nidentifier:"
    #    (general identifier pattern: catches any YAML key name, custom or standard)
    $newFm = [regex]::Replace($newFm, "(\S)[ \t]+([a-zA-Z_][a-zA-Z0-9_-]*):[ \t]", "`$1`r`n`$2: ")

    # 3. Convert ANY field with inline wikilinks `field: [[A]], [[B]]` to YAML list.
    #    Pattern uses double-bracket [[...]] which is wikilink-only (not YAML inline array).
    $newFm = [regex]::Replace($newFm, "(?m)^([a-zA-Z_][a-zA-Z0-9_-]*):\s+(\[\[.+\]\].*)$", {
        param($m)
        $key = $m.Groups[1].Value
        $rest = $m.Groups[2].Value
        $items = [regex]::Matches($rest, '\[\[[^\]]+\]\]')
        $lines = ($items | ForEach-Object { '- "' + $_.Value + '"' }) -join "`r`n"
        "${key}:`r`n$lines"
    })

    # 4. Split "key: - value" -> "key:\n- value" (first list item glued to key)
    $newFm = [regex]::Replace($newFm, "(?m)^([a-zA-Z_][a-zA-Z0-9_-]*):\s+(-\s+.*)$", "`$1:`r`n`$2")

    # 5. Normalize list-item indent: any leading whitespace before `- ` -> remove
    #    (fixes mixed 0/2-space indents in YAML lists which break parsing)
    $newFm = [regex]::Replace($newFm, "(?m)^[ \t]+(-\s)", "`$1")

    if ($newFm -ne $fmText) {
        return $text.Replace($fmFull, "---`r`n$newFm`r`n---")
    }
    return $text
}

# --- VALIDATE --------------------------------------------------------
Log "=== Validate ===" Cyan
if (-not (Test-Path $vault))  { Log "ERROR: vault not found: $vault" Red; exit 1 }
if (-not (Test-Path $kryzu))  { Log "ERROR: kryzu-net not found: $kryzu" Red; exit 1 }
Log "  vault:   $vault" Gray
Log "  kryzu:   $kryzu" Gray
Log "  content: $content" Gray
if ($DryRun)  { Log "  mode: DRY RUN (no changes)" Yellow }
if ($NoBuild) { Log "  mode: NoBuild (skip rebuild)" Yellow }

# --- CLEAN content/ --------------------------------------------------
Log "`n=== Clean content/ ===" Cyan
if (Test-Path $content) {
    $removed = 0
    Get-ChildItem $content -Force | Where-Object {
        $preserveInContent -notcontains $_.Name
    } | ForEach-Object {
        if ($DryRun) {
            Log "  [dry] would remove: $($_.Name)" Gray
        } else {
            Remove-Item $_.FullName -Recurse -Force
            if ($Verbose) { Log "  removed: $($_.Name)" Gray }
            $removed++
        }
    }
    if (-not $DryRun) { Log "  cleaned: $removed items" Green }
} else {
    if (-not $DryRun) {
        New-Item $content -ItemType Directory | Out-Null
        Log "  created: content/" Green
    }
}

# --- SYNC vault -> content/ with normalization ----------------------
Log "`n=== Sync vault -> content/ ===" Cyan
$copiedFiles = 0
$skippedFiles = 0
$normalizedFiles = 0
$skippedDirs = New-Object System.Collections.Generic.HashSet[string]

Get-ChildItem $vault -Recurse -Force -File -ErrorAction SilentlyContinue | ForEach-Object {
    $absPath = $_.FullName
    $rel = $absPath.Substring($vault.Length).TrimStart('\').TrimStart('/')

    if (Should-ExcludePath $absPath $vault) {
        $segments = $rel -split '[\\/]'
        $topDir = $segments[0]
        if ($topDir -ne $_.Name -and (Should-ExcludeSegment $topDir)) {
            $null = $skippedDirs.Add($topDir)
        }
        $skippedFiles++
        if ($Verbose) { Log "  skip: $rel" DarkGray }
        return
    }

    $dst = Join-Path $content $rel
    $dstDir = Split-Path $dst -Parent

    if ($DryRun) {
        Log "  [dry] $rel" Gray
    } else {
        if (-not (Test-Path $dstDir)) {
            New-Item $dstDir -ItemType Directory -Force | Out-Null
        }

        # For .md files: read, normalize YAML, write. Other files: plain copy.
        if ($_.Extension -eq ".md") {
            $text = Get-Content -Raw -Encoding UTF8 $absPath
            $normalized = Normalize-Yaml $text
            if ($normalized -ne $text) {
                $normalizedFiles++
                if ($Verbose) { Log "  norm: $rel" Magenta }
            }
            Set-Content -Path $dst -Value $normalized -Encoding UTF8 -NoNewline
        } else {
            Copy-Item $absPath $dst -Force
        }
        if ($Verbose) { Log "  copy: $rel" Gray }
    }
    $copiedFiles++
}

Log "  copied files:    $copiedFiles" Green
Log "  filtered out:    $skippedFiles" Gray
Log "  YAML normalized: $normalizedFiles" Magenta
if ($skippedDirs.Count -gt 0) {
    Log "  excluded top-level dirs:" Gray
    $skippedDirs | Sort-Object | ForEach-Object { Log "    $_" Gray }
}

# --- GIT AUTO-COMMIT (so Quartz can read accurate dates from git) ---
Log "`n=== Git auto-commit ===" Cyan
$gitAvailable = $null -ne (Get-Command git -ErrorAction SilentlyContinue)
if (-not $gitAvailable) {
    Log "  git not found in PATH, skipping" Yellow
} else {
    Push-Location $kryzu
    try {
        # Initialize repo on first run
        if (-not (Test-Path ".git")) {
            if ($DryRun) {
                Log "  [dry] would: git init + create .gitignore" Gray
            } else {
                Log "  initializing git repo..." Gray
                & git init -q
                & git config user.email "kryzu-net@local"
                & git config user.name "kryzu-net auto-sync"
                # Sensible .gitignore for Quartz project
                $gi = "node_modules/`r`npublic/`r`n.quartz-cache/`r`n*.log`r`n"
                Set-Content -Path ".gitignore" -Value $gi -Encoding UTF8 -NoNewline
                Log "  created .gitignore" Gray
            }
        }

        if ($DryRun) {
            Log "  [dry] would: git add . && git commit" Gray
        } else {
            & git add -A 2>$null
            # Check if anything is staged
            & git diff --cached --quiet 2>$null
            if ($LASTEXITCODE -ne 0) {
                $msg = "Auto-sync from vault $(Get-Date -Format 'yyyy-MM-dd HH:mm')"
                & git commit -q -m $msg 2>$null
                if ($LASTEXITCODE -eq 0) {
                    Log "  committed: $msg" Green
                } else {
                    Log "  commit failed (likely no user.email/name set)" Yellow
                }
            } else {
                Log "  nothing changed since last commit" Gray
            }
        }
    } finally {
        Pop-Location
    }
}

# --- BUILD -----------------------------------------------------------
if ($NoBuild) {
    Log "`n=== Build skipped (NoBuild) ===" Yellow
} else {
    Log "`n=== Quartz rebuild ===" Cyan
    if ($DryRun) {
        Log "  [dry] would run: npx quartz build" Gray
    } else {
        Push-Location $kryzu
        try {
            if (Test-Path ".\.quartz-cache") {
                Remove-Item ".\.quartz-cache" -Recurse -Force -ErrorAction SilentlyContinue
                if ($Verbose) { Log "  cleared .quartz-cache" Gray }
            }
            & npx quartz build
            if ($LASTEXITCODE -ne 0) {
                Log "  BUILD FAILED (exit $LASTEXITCODE)" Red
                Pop-Location
                exit 1
            }
        } finally {
            Pop-Location
        }
    }
}

# --- POST-BUILD: root files injection + cleanup ----------------------
# Quartz wipes public/ on every build, so root-level files (.htaccess,
# robots.txt) must be re-injected after the build from deploy-extras/.
# Also strips files that must never be served publicly.
if (-not $DryRun) {
    Log "`n=== Post-build: root files + cleanup ===" Cyan
    $publicDir = Join-Path $kryzu "public"
    $extras    = Join-Path $kryzu "deploy-extras"
    if (Test-Path $publicDir) {
        # 1. Inject .htaccess and robots.txt into the SITE ROOT
        foreach ($f in @(".htaccess", "robots.txt")) {
            $src = Join-Path $extras $f
            if (Test-Path $src) {
                Copy-Item $src (Join-Path $publicDir $f) -Force
                Log "  injected: $f" Green
            } else {
                Log "  WARN: missing $src" Yellow
            }
        }
        # 2. Remove misplaced /static/robots.txt — crawlers read ONLY /robots.txt
        $staleRobots = Join-Path $publicDir "static\robots.txt"
        if (Test-Path $staleRobots) { Remove-Item $staleRobots -Force; Log "  removed: static/robots.txt" Gray }
        # 3. Defensive: strip anything that must never be public
        foreach ($junk in @("deploy_depersonalization.ps1", "Obsidian_vault_gotoviy")) {
            $jp = Join-Path $publicDir $junk
            if (Test-Path $jp) { Remove-Item $jp -Recurse -Force; Log "  removed junk: $junk" Gray }
        }
    } else {
        Log "  public/ not found, skipped" Yellow
    }
}

# --- SUMMARY ---------------------------------------------------------
Log "`n=== Done ===" Green
if (-not $DryRun -and -not $NoBuild) {
    $publicDir = Join-Path $kryzu "public"
    if (Test-Path $publicDir) {
        $count = (Get-ChildItem $publicDir -Recurse -File).Count
        Log "  files in public/: $count" Gray
    }
}
Log ""
Log "Next: upload via FileZilla" Cyan
Log "  1. Open FileZilla"
Log "  2. Connect: ftp://45.137.159.232 (user: u373864444.kryzu.net)"
Log "  3. Left:  C:\Users\User\kryzu-net\public\"
Log "  4. Right: public_html/"
Log "  5. Ctrl+A on left, drag to right"
Log "  6. On conflict: 'Overwrite if source newer'"
Log "  7. Then Ctrl+F5 on https://kryzu.net/"
Log ""
Log "Hints:" Gray
Log "  -DryRun    preview without changes"
Log "  -NoBuild   sync only, skip rebuild"
Log "  -Verbose   detailed log (incl. which files got YAML-normalized)"
