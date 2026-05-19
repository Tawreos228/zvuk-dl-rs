# zvuk-dl GUI

Графическая обёртка для `zvuk-dl.exe` под Windows. Apple-style тёмная тема,
WPF, без внешних зависимостей (PowerShell + .NET — есть в каждой Windows 10/11).

![icon](zvuk-dl-icon.png)

## Возможности

- Поле для токена с маскировкой и кнопкой «Где взять?» (инструкция)
- Несколько ссылок за раз (трек / релиз / плейлист / аудиокнига)
- Выбор папки с запоминанием между запусками
- Качество — segmented control (FLAC / MP3-high / MP3-mid)
- Скорость — три пресета (По одному / Быстро / Максимум)
- iOS-style тоггл «Вшивать обложку» (лишний `cover.jpg` удаляется автоматически)
- Тёмный title bar (через DWM API)
- Pre-check FLAC — если для какого-то трека на zvuk нет FLAC, спросит подтверждение
  (чтобы не удивляться, что качается MP3)
- Лог в реальном времени с автопрокруткой, кнопка «Стоп»

## Требования

- Windows 10 (build 1607+) или Windows 11
- PowerShell 5.1+ (уже есть в системе)
- `zvuk-dl.exe` рядом со скриптом (бери из [Releases](../../releases))
- Активная платная подписка на zvuk.com
- *(опционально)* [ImageMagick](https://imagemagick.org) — для ресайза обложки.
  Без него обязательно `--resize-cover=false` (GUI это делает автоматически).

## Установка

1. Скачай свежий zip из [Releases](../../releases) и распакуй куда-нибудь
   (например `C:\Tools\zvuk-dl\`).
2. Скопируй содержимое папки `gui/` в ту же папку, где лежит `zvuk-dl.exe`.
3. Создай рядом файл `.env` с одной строкой:
   ```
   TOKEN=твой_токен_с_zvuk_точка_com
   ```
   Как получить токен — нажми «Где взять?» в GUI или смотри
   [инструкцию автора](../README.md#getting-your-personal-token).
4. *(опционально)* Создай ярлык на рабочем столе:
   - правый клик на `zvuk-dl-gui.ps1` → **Создать ярлык**
   - правый клик на ярлыке → **Свойства**
   - **Объект**:
     ```
     powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "C:\путь\к\zvuk-dl-gui.ps1"
     ```
   - **Значок** → выбери `zvuk-dl.ico` из той же папки
5. Двойной клик по ярлыку — открывается окно.

## Структура файлов в runtime-папке

```
my-zvuk-dl-folder/
├── zvuk-dl.exe         ← из релиза
├── zvuk-dl-gui.ps1     ← этот GUI
├── make-icon.ps1       ← генератор иконки (опц.)
├── zvuk-dl.ico         ← иконка для ярлыка
├── zvuk-dl-icon.png    ← иконка для шапки окна
├── .env                ← TOKEN=... (создаёшь сам, в git не уходит)
├── gui-settings.json   ← создаётся автоматически
└── downloads/          ← по умолчанию сюда качается
```

## Если ярлык не запускается

Если PowerShell-политика блокирует скрипт, разрешите её один раз:
```powershell
Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned
```

## Иконка

Если хочешь свою — отредактируй `make-icon.ps1` (параметры цвета, высот столбиков,
радиуса) и запусти:
```powershell
powershell -ExecutionPolicy Bypass -File make-icon.ps1
```
Сгенерируются `zvuk-dl.ico` (multi-size) и `zvuk-dl-icon.png` (128px).

## Известные особенности

- **GUI работает только под Windows.** Это WPF-приложение, под Linux/macOS
  нужен другой подход (CLI и так есть).
- **GUI не пересоберёт `zvuk-dl.exe`** — он только запускает уже собранный.
  Если хочется собрать самому: `cargo build --release` из корня репозитория.
- **На сборники с длинными именами** (12+ артистов) требуется
  [LongPathsEnabled](https://learn.microsoft.com/en-us/windows/win32/fileio/maximum-file-path-limitation)
  в реестре Windows — обычно уже включено в Win11.
