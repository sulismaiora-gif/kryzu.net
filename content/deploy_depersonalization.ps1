# =====================================================================
# Депрезонификація vault: повний deployment-скрипт
# =====================================================================
# Що робить:
#   1. Переносить оновлені файли з workspace folder у актуальний vault
#   2. ВИДАЛЯЄ два старі файли-кейси з vault (бо robocopy їх не видаляє)
#   3. Запускає масову заміну у весь vault (на випадок, якщо у файлах,
#      яких немає у workspace folder, лишилися згадки)
#   4. Запускає update-kryzu.ps1 + npx quartz build
#   5. Виводить підсумкову статистику
#
# Запустити з: PowerShell у вікні з повноваженнями користувача
# =====================================================================

$ErrorActionPreference = "Stop"

$WORKSPACE = "C:\Users\User\OneDrive\Documents\Claude\Projects\Бескризисная экономика развивающаяся согласно стадиям Этногенеза\vault-files-to-merge"
$VAULT = "C:\Users\User\obsidian-vault\Obsidian Vault"
$KRYZU = "C:\Users\User\kryzu-net"

Write-Host "=== Крок 1: robocopy workspace -> vault ===" -ForegroundColor Cyan
robocopy "$WORKSPACE" "$VAULT" /E /NJH /NJS /NDL /NC /NS
Write-Host ""

# ---------------------------------------------------------------------
Write-Host "=== Крок 2: видалити два старі кейс-файли з vault ===" -ForegroundColor Cyan
$obsoleteFiles = @(
    "wiki\concepts\Кейс_Арестовича_стратегія_реорієнтації.md",
    "wiki\concepts\Жигинас_КРС_Простір_злагоди_кейс.md"
)
foreach ($f in $obsoleteFiles) {
    $full = Join-Path $VAULT $f
    if (Test-Path $full) {
        Remove-Item $full -Force
        Write-Host "  ✓ Видалено: $f" -ForegroundColor Green
    } else {
        Write-Host "  (вже немає): $f" -ForegroundColor DarkGray
    }
}
Write-Host ""

# ---------------------------------------------------------------------
Write-Host "=== Крок 3: bulk-заміна на випадок залишкових згадок ===" -ForegroundColor Cyan
$replacements = @(
    @{ Old = 'Арестовичами';  New = 'Інструменталістами' }
    @{ Old = 'Арестовичем';   New = 'Інструменталістом' }
    @{ Old = 'Арестовичу';    New = 'Інструменталісту' }
    @{ Old = 'Арестовича';    New = 'Інструменталіста' }
    @{ Old = 'Арестовичі';    New = 'Інструменталісти' }
    @{ Old = 'Арестович';     New = 'Інструменталіст' }
    @{ Old = 'Романенками';   New = 'Резонаторами' }
    @{ Old = 'Романенком';    New = 'Резонатором' }
    @{ Old = 'Романенку';     New = 'Резонатору' }
    @{ Old = 'Романенка';     New = 'Резонатора' }
    @{ Old = 'Романенки';     New = 'Резонатори' }
    @{ Old = 'Романенко';     New = 'Резонатор' }
    @{ Old = 'Дацюками';      New = 'Епістемологами' }
    @{ Old = 'Дацюком';       New = 'Епістемологом' }
    @{ Old = 'Дацюку';        New = 'Епістемологу' }
    @{ Old = 'Дацюка';        New = 'Епістемолога' }
    @{ Old = 'Дацюки';        New = 'Епістемологи' }
    @{ Old = 'Дацюк';         New = 'Епістемолог' }
    @{ Old = 'Жигинасами';    New = 'Дескрипторами' }
    @{ Old = 'Жигинасом';     New = 'Дескриптором' }
    @{ Old = 'Жигинасу';      New = 'Дескриптору' }
    @{ Old = 'Жигинаса';      New = 'Дескриптора' }
    @{ Old = 'Жигинаси';      New = 'Дескриптори' }
    @{ Old = 'Жигинас';       New = 'Дескриптор' }
)

$mdFiles = Get-ChildItem -Path $VAULT -Filter "*.md" -Recurse -File
$modifiedCount = 0
foreach ($file in $mdFiles) {
    $content = [System.IO.File]::ReadAllText($file.FullName, [System.Text.Encoding]::UTF8)
    $orig = $content
    foreach ($r in $replacements) {
        $content = $content -creplace "\b$($r.Old)\b", $r.New
    }
    if ($content -ne $orig) {
        [System.IO.File]::WriteAllText($file.FullName, $content, [System.Text.UTF8Encoding]::new($false))
        Write-Host "  ✓ Виправлено: $($file.Name)" -ForegroundColor Green
        $modifiedCount++
    }
}
Write-Host "  Файлів виправлено: $modifiedCount" -ForegroundColor DarkGray
Write-Host ""

# ---------------------------------------------------------------------
Write-Host "=== Крок 4: фінальна перевірка прізвищ у vault ===" -ForegroundColor Cyan
foreach ($surname in @('Арестович', 'Романенко', 'Дацюк', 'Жигинас')) {
    $found = Get-ChildItem -Path $VAULT -Filter "*.md" -Recurse -File |
             Select-String -Pattern "\b$surname\b" -CaseSensitive
    if ($found) {
        Write-Host "  ⚠ '$surname' ще присутнє в:" -ForegroundColor Yellow
        $found | ForEach-Object { Write-Host "    $($_.Path):$($_.LineNumber)" }
    } else {
        Write-Host "  ✓ '$surname': прибрано повністю" -ForegroundColor Green
    }
}
Write-Host ""

# ---------------------------------------------------------------------
Write-Host "=== Крок 5: rebuild kryzu.net ===" -ForegroundColor Cyan
Set-Location $KRYZU
& ".\update-kryzu.ps1"
Write-Host ""
Write-Host "=== Крок 6: явний quartz build ===" -ForegroundColor Cyan
& npx quartz build 2>&1 | Tee-Object -FilePath "$KRYZU\build.log"
Write-Host ""

Write-Host "=== ГОТОВО ===" -ForegroundColor Green
Write-Host "Перевір ${KRYZU}\public\wiki\concepts\ — там мають бути:" -ForegroundColor Cyan
Write-Host "  Keys_Instrumentalista_strategiya_reoriientaciyi.html (приблизно)"
Write-Host "  Keys_Deskriptora_deskriptivna_platforma.html (приблизно)"
Write-Host "  (точна форма залежить від transliteration plugin)"
Write-Host ""
Write-Host "Потім FileZilla → залий public/ у public_html/ з overwrite if newer."
Write-Host "Ctrl+F5 на kryzu.net для перевірки."
