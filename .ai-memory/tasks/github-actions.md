---
summary: "GitHub Actions: verify/Linux x64+arm64/web/android/release; ловушка deb-glob (sudoku_*.deb) — проверить число ассетов в следующем Release."
sources:
  - ../../.github/workflows/build.yml
  - ../../CHANGELOG.md
---

# GitHub Actions CI/CD

- Запуски: push в `master`, PR, теги `v*`. Jobs: `verify`, Linux-matrix `x64`/`arm64`, `web`, `android`, `release` (только по тегу).
- Имена пакетов: tgz `sudoku-<version>-<arch>.tar.gz`, deb `sudoku_<version>-1_<deb_arch>.deb`, rpm `sudoku-<version>-1.<rpm_arch>.rpm`, APK `sudoku-<version>-android.apk`, web `sudoku-<version>-web.tar.gz`.
- **Ловушка, найденная на `v1.2.1`:** в `upload-artifact` стоял шаблон `sudoku-*.deb`, который не совпадает с реальным `sudoku_1.2.1-1_amd64.deb` (underscore после `sudoku`). `.deb` не попали ни в артефакты, ни в Release — выложились только 6 ассетов из 8. Шаблон исправлен на `sudoku_*.deb`; правка закоммичена (`de55def`) и запушена, в релизе `v1.2.2` проверено: `gh release view v1.2.2` — 8 ассетов, оба `.deb` (amd64/arm64) на месте.
- **Проверка при каждом релизе:** после тега сверить `gh release view <tag>` — должно быть 8 ассетов: tgz x86_64/aarch64, deb amd64/arm64, rpm x86_64/aarch64, APK, web tar.gz. Если deb снова отсутствуют — первым делом смотреть шаблон в `upload-artifact`.
- arm64-ветка не использует `flutter-action`: официальный SDK-архив есть только для x64. На `ubuntu-24.04-arm` Flutter клонируется из git-тега, затем загружает arm64 Dart SDK/engine; сборка идёт в `build/linux/arm64/release/bundle`.
- Release notes берутся из секции CHANGELOG с версией тега; при повторном запуске тега `gh release upload --clobber`.
- Ранее падал rpm: в `%install` не создавался `%{buildroot}/usr/share/icons`, из-за чего `cp -a hicolor ...` клал каталог не туда и `%files` не находил `/usr/share/icons/hicolor`. Исправлено в workflow.
