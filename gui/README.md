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

## Установка (для конечного пользователя)

1. Скачай свежий zip-архив из [Releases](../../releases).
2. Распакуй куда угодно (например `C:\Tools\zvuk-dl\`).
3. Двойной клик по **`zvuk-dl.bat`**.
4. При первом запуске согласись на «Создать ярлык на рабочем столе» — дальше запускаешь оттуда.
5. В окне приложения вставь свой токен с zvuk.com, ссылку на трек/релиз/плейлист и жми **Скачать**. Токен сохранится автоматически.

Как получить токен — нажми кнопку **«Где взять?»** в самом окне.

## Структура runtime-папки (после распаковки release-zip)

```
my-zvuk-dl-folder/
├── zvuk-dl.bat         ← кликабельный лаунчер
├── zvuk-dl.exe         ← собственно скачиватель
├── zvuk-dl-gui.ps1     ← GUI (вызывается из .bat)
├── make-icon.ps1       ← генератор иконки (опц.)
├── zvuk-dl.ico         ← иконка для ярлыка
├── zvuk-dl-icon.png    ← иконка в шапке окна
├── .env                ← создаётся автоматически после ввода токена
├── gui-settings.json   ← создаётся автоматически
└── downloads/          ← по умолчанию сюда качается
```

## Запуск из исходников (для разработчиков)

В этом репо `gui/` лежит рядом с `src/`. Чтобы GUI нашёл бинарь:

```powershell
cargo build --release          # соберёт target\release\zvuk-dl.exe
powershell -ExecutionPolicy Bypass -File gui\zvuk-dl-gui.ps1
```

Скрипт сам найдёт `zvuk-dl.exe` в `..\target\release\` и `.env` в корне репо.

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
