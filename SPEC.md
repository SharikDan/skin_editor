# 📋 SPEC.md — Minecraft Skin Editor (Android, Flutter)

Документ для передачи нейросети/разработчику. Содержит текущее состояние, архитектуру, соглашения и дорожную карту.

---

## 1. Общее описание

- **Проект:** редактор скинов Minecraft Bedrock/PE (64×64) для Android.
- **Стек:** Flutter (Dart), сборка APK через GitHub Actions.
- **Репозиторий:** `https://github.com/SharikDan/skin_editor` (ветка `main`).
- **Целевая аудитория:** игроки Minecraft PE, рисующие кастомные скины вручную, включая 4D-элементы.
- **Ключевые особенности:** ввод цветов по HEX, второй слой (Overlay), подложка-референс, UV-шаблон, Undo/Redo.

---

## 2. Текущее состояние (реализовано)

### Файлы

```text
skin_editor/
├─ .github/workflows/build.yml
├─ pubspec.yaml
└─ lib/
   ├─ main.dart
   ├─ palette.dart
   ├─ pixel_canvas.dart
   ├─ editor_screen.dart
   └─ skin_exporter.dart
```

### Зависимости (`pubspec.yaml`)

```yaml
dependencies:
  flutter: { sdk: flutter }
  image: ^4.1.7
  path_provider: ^2.1.3
  image_picker: ^1.1.2
```

### Функционал

- Холст 64×64 с сеткой (pinch-zoom **не реализован**, холст в `AspectRatio 1:1`).
- Два слоя: `_base` и `_overlay` (переключение иконкой `layers`).
- Инструменты: карандаш, ластик, пипетка (`Icons.colorize`).
- Палитра из 10 цветов + диалог ввода `#RRGGBB` (иконка `tag`).
- Undo/Redo: стек до 50 шагов, шаг = один штрих (drag).
- Референс-подложка: загрузка через `image_picker`, прозрачность 10–100%, скрытие.
- UV-шаблон: 12 зон (Head/Torso/R-Arm/R-Leg/L-Arm/L-Leg × base/overlay) с подписями.
- Экспорт PNG 64×64 (overlay приоритетнее base, пустые пиксели — прозрачные).

### Палитра (фиксированная)

| Буква | HEX | Назначение |
|---|---|---|
| K | `#0E0710` | чёрный |
| P | `#1F0D17` | сливово-чёрный |
| M | `#3A0C1A` | бордовый |
| B | `#7D1126` | багровый |
| S | `#EED2D9` | кожа |
| W | `#FAF3F7` | белый |
| R | `#C41E3A` | красный |
| G | `#9C9096` | серый |
| D | `#6A0D1E` | тень красного |
| H | `#D96B80` | румянец |

---

## 3. Архитектура

### `main.dart`

`SkinEditorApp` → `MaterialApp` (тёмная тема Material 3) → `EditorScreen`.

### `palette.dart`

- `SkinPalette.defaults` — `Map<String, Color>`.
- `toHex(Color)`, `fromHex(String)` — конвертация.

### `pixel_canvas.dart`

- `UvRegion(x1, y1, x2, y2, label)` — описание прямоугольника в UV-координатах.
- `PixelCanvas` — `StatefulWidget`: `GestureDetector` (pan/tap) + `CustomPaint`.
- `_PixelPainter`: последовательно рисует фон → референс → пиксели → сетку → UV-шаблон.
- Колбэки: `onPixelChanged`, `onPicked`, `onStrokeStart`, `onStrokeEnd`.

### `editor_screen.dart`

- Состояние: `_base`, `_overlay`, `_showOverlay`, `_color`, `_eraser`, `_picker`.
- История: `_history` / `_future` — списки `_HistoryEntry(base, overlay)`.
- Снимок «до штриха»: `_baseBeforeStroke` / `_overlayBeforeStroke`.
- `_pickReference()`, `_showOpacityDialog()`, `_pickHex()`, `_export()`.
- UI: `AppBar` (undo, redo, layers, grid, PopupMenu), холст, тулбар, палитра.

### `skin_exporter.dart`

- `SkinExporter.export({base, overlay}) → File`.
- Использует `package:image`, сохраняет PNG 64×64.
- **Важно:** в файле должен быть `import 'dart:ui';` (иначе `Color` не найден).

---

## 4. Сборка и деплой

### GitHub Actions (`.github/workflows/build.yml`)

```yaml
name: Build APK
on:
  push:
    branches: [ main ]
  workflow_dispatch:
jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-java@v4
        with: { distribution: 'zulu', java-version: '17' }
      - uses: subosito/flutter-action@v2
        with: { flutter-version: '3.29.0', channel: 'stable' }
      - name: Ensure Android platform
        run: |
          if [ ! -d android ]; then
            flutter create --platforms=android .
          fi
      - name: Patch NDK version
        run: |
          sed -i 's/ndkVersion = flutter.ndkVersion/ndkVersion = "27.0.12077973"/' android/app/build.gradle.kts || true
          sed -i 's/ndkVersion flutter.ndkVersion/ndkVersion "27.0.12077973"/' android/app/build.gradle || true
      - run: flutter clean
      - run: flutter pub get
      - run: flutter build apk --release
      - uses: actions/upload-artifact@v4
        with:
          name: skin-editor-apk
          path: build/app/outputs/flutter-apk/app-release.apk
```

### Правила работы с git

- Ветка `main` — релизная. Пуш только через `git pull --rebase origin main` → `git push origin main`.
- При конфликте в `build.yml` — принимать локальную (свою) версию:
  `git checkout --theirs .github/workflows/build.yml`, затем `git add`, `git rebase --continue`.
- Коммиты — по пакетам: `"Package N: <краткое описание>"`.

### Известные грабли

- **NDK 27.0.12077973** — обязателен для `image_picker`, `path_provider_android`, `file_picker`. Патчится `sed` в workflow.
- **`flutter create --platforms=android .`** — генерирует `android/` на раннере, если папки нет. Не коммитить `android/` без необходимости.
- **`Color` не найден** в `skin_exporter.dart` — нужен `import 'dart:ui';`.
- **`share_plus`** — удалён, не возвращать без явной необходимости.
- **`flutter.ndkVersion`** — не использовать, только хардкод `"27.0.12077973"`.

---

## 5. Соглашения по коду

- **Dart SDK:** `>=3.3.0 <4.0.0`, Flutter `3.29.0`.
- **Стиль:** Material 3, `useMaterial3: true`, тёмная тема.
- **Именование:** `snake_case` для файлов, `CamelCase` для классов, `_prefixed` для приватных.
- **Комментарии:** по минимуму, только неочевидные места (NDK, UV-координаты, HEX-конвертация).
- **Никаких новых зависимостей** без явного согласования (каждая — потенциальный NDK/AGP-конфликт).
- **Русский язык** в UI и комментариях допустим; код и идентификаторы — латиница.
- **Экспорт** — всегда 64×64, PNG, overlay приоритетнее base, пустые пиксели → alpha 0.

---

## 6. Дорожная карта (не реализовано)

### Пакет 2 — Инструменты рисования

- [ ] Заливка (`flood fill`) — 4-связная, по совпадению цвета.
- [ ] Линия (drag от точки к точке, Bresenham).
- [ ] Прямоугольник (drag, контур + опционально заливка).
- [ ] Eyedropper с показом HEX под пальцем в `SnackBar`.
- [ ] Индикатор текущего цвета (квадрат + HEX) в тулбаре.

### Пакет 3 — Файлы

- [ ] Импорт готового PNG 64×64 (`file_picker` или `image_picker`) с раскладкой в `_base`/`_overlay`.
- [ ] Сохранение/загрузка проекта в JSON (пиксели + палитра + метаданные).
- [ ] Шаринг PNG через Android share intent.
- [ ] Автосохранение черновика (`SharedPreferences` / `path_provider`).

### Пакет 4 — 4D-геометрия

- [ ] JSON-манифест 4D-элементов (уши, хвост, волосы): список костей с UV-координатами и трансформами.
- [ ] Экспорт `.mcpack` (Bedrock: `manifest.json` + `geometry.json` + PNG).
- [ ] 3D-превью через `CustomPainter` или `flutter_cube` / `three_dart`.

### Пакет 5 — UX

- [ ] Pinch-to-zoom + pan на холсте (сейчас жёстко 1:1).
- [ ] Пользовательские палитры (сохранение своих цветов).
- [ ] Настройка толщины/видимости сетки.
- [ ] Светлая тема (опционально).
- [ ] Кнопка «Сбросить скин».

---

## 7. Формат постановки задач нейросети

При запросе доработок указывать:

1. **Пакет / фича** из дорожной карты (например, «Пакет 2: flood fill»).
2. **Затрагиваемые файлы** (какие перезаписать полностью, какие — патчить).
3. **Ограничения** (новые зависимости — только если реально нужны; сохранять совместимость с NDK 27).
4. **Definition of Done**: APK собирается зелёным в Actions, фича работает на устройстве.

**Пример промпта:**

> Реализуй Пакет 2: заливка (4-связная, по совпадению цвета). Перезапиши `pixel_canvas.dart` и `editor_screen.dart`. Добавь кнопку `Icons.format_color_fill` в тулбар. Учти, что flood fill работает только в пределах текущего слоя и не выходит за UV-остров (границы — по `UvRegion`). Новых зависимостей не добавлять.

---

## 8. Критерии готовности (DoD)

- ✅ `flutter build apk --release` проходит без ошибок.
- ✅ APK устанавливается на Android 7+ и запускается.
- ✅ Сборка зелёная в GitHub Actions.
- ✅ Нет предупреждений `Color not found`, `package not found`, `ndkVersion mismatch`.
- ✅ Существующий функционал не сломан (Undo/Redo, референс, UV-шаблон, экспорт).