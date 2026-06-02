# kryzu.net — Бескризисная экономика этногенеза

> Открытая вики-платформа теоретического проекта о этногенезе, цивилизациях, геополитике и философии истории.
> Сайт: **[kryzu.net](https://kryzu.net)**

Репозиторий содержит исходники сайта (сборка на [Quartz v4](https://quartz.jzhao.xyz/)) и контент вики. Проект ведётся коллективно под общей редакцией **«Редакция kryzu.net»** и носит некоммерческий просветительский характер.

---

## 🇷🇺 Русский

### Структура

```
content/          — материалы вики (Markdown): концепции, цивилизации,
                    архетипы, мыслители, источники + страницы about/contacts/privacy/terms
quartz/           — движок сайта (Quartz v4), компоненты и стили
deploy-extras/    — .htaccess и robots.txt, впрыскиваются в корень при сборке
quartz.config.ts  — конфигурация сайта (тема, плагины, аналитика)
quartz.layout.ts  — раскладка страниц и футер
update-kryzu.ps1  — синхронизация vault → content + сборка + подготовка к деплою
```

### Локальная сборка

```bash
npm install              # один раз
npx quartz build --serve # локальный предпросмотр на http://localhost:8080
```

### Полный цикл обновления (рабочий процесс)

```powershell
.\update-kryzu.ps1       # синк из Obsidian-vault, нормализация YAML, git-commit,
                         # сборка Quartz, впрыск .htaccess + robots.txt в public/
```

Параметры: `-DryRun` (предпросмотр), `-NoBuild` (только синк), `-Verbose` (подробный лог).

### Деплой

Хостинг — Hostinger (LiteSpeed/Apache). Содержимое папки `public/` загружается по FTP в `public_html/` (через FileZilla, «перезаписать если новее»). Папка `public/` в git не хранится (см. `.gitignore`).

### Аналитика и приватность

Используется [Plausible](https://plausible.io/) — без cookie и персональных данных. Подробнее: страница [Приватность](https://kryzu.net/privacy).

### Лицензии

- **Контент** (тексты в `content/`): [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) — см. [`CONTENT-LICENSE.md`](CONTENT-LICENSE.md). © «Редакция kryzu.net».
- **Код сайта** (движок Quartz): [MIT](LICENSE.txt) © jackyzha0 и контрибьюторы Quartz.

---

## 🇬🇧 English

**kryzu.net — Crisis-Free Economy of Ethnogenesis** is an open wiki platform of a
theoretical project on ethnogenesis, civilizations, geopolitics and the philosophy of
history. It is a non-commercial, collectively edited initiative (**"kryzu.net Editorial"**).

### Repository layout

```
content/          — wiki materials (Markdown) + about / contacts / privacy / terms pages
quartz/           — site engine (Quartz v4), components and styles
deploy-extras/    — .htaccess and robots.txt, injected into site root at build time
quartz.config.ts  — site configuration (theme, plugins, analytics)
quartz.layout.ts  — page layout and footer
update-kryzu.ps1  — vault → content sync + build + deploy preparation
```

### Build locally

```bash
npm install
npx quartz build --serve   # preview at http://localhost:8080
```

### Deploy

Static `public/` output is uploaded over FTP to `public_html/` on the host
(LiteSpeed/Apache). The `public/` folder is not tracked in git.

### Licensing

- **Content** (`content/`): [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) —
  see [`CONTENT-LICENSE.md`](CONTENT-LICENSE.md). © "kryzu.net Editorial".
- **Site code** (Quartz engine): [MIT](LICENSE.txt) © jackyzha0 and Quartz contributors.

---

Built with [Quartz v4](https://quartz.jzhao.xyz/).
