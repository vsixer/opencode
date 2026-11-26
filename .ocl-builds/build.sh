#!/usr/bin/env bash
# Сборка локального форка opencode в .ocl-builds/{prod,dev}/opencode.
#
# Отличие prod от dev — только канал (OPENCODE_CHANNEL), зашиваемый в бинарь
# на этапе компиляции. Имя файла БД выбирается по каналу автоматически:
#   latest/prod → ~/.local/share/opencode/opencode.db
#   dev         → ~/.local/share/opencode/opencode-dev.db
#
# Использование: ocl-build [prod|dev|all]   (по умолчанию all)

set -euo pipefail

REPO="/home/vsixer/Projects/opencode"
OUT="$REPO/.ocl-builds"
PKG="$REPO/packages/cli"

usage() {
  cat <<EOF
Usage: ocl-build [prod|dev|all]
  prod  — release-сборка (канал latest,   opencode.db)
  dev   — dev-сборка     (канал dev,      opencode-dev.db)
  all   — обе версии (по умолчанию)
EOF
}

# Версию берём из package.json репозитория и добавляем суффикс форка.
# npm-пакет opencode-ai заморожен на ветке 1.x (latest = 1.19.5, версий 2.x в
# нём нет), поэтому его версия не отражает состояние форка и дала бы ложный
# даунгрейд запечённой версии. +vsixer — это semver build-metadata: виден в
# --version, но не ломает semver.satisfies для плагинов и не вызывает
# фолс-наг об обновлении (в отличие от prerelease -vsixer).
# Извлекаем sed'ом: package.json — это JSONC, require() его не читает.
fork_version() {
  local base
  base="$(sed -n 's/^[[:space:]]*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$PKG/package.json" | head -n1)"
  if [[ -z "$base" ]]; then
    echo "ERROR: не удалось прочитать версию из $PKG/package.json" >&2
    return 1
  fi
  printf '%s\n' "${base}+vsixer"
}

# Сборка одной платформой (--single) создаёт dist/{pkg}-{os}-{arch}/bin/opencode
# (upstream переименовал артефакт opencode-* → cli-* после переезда пакета).
find_binary() {
  local found
  found=$(ls "$PKG"/dist/*/bin/opencode 2>/dev/null | head -n1 || true)
  if [[ -z "$found" ]]; then
    echo "ERROR: собранный бинарь не найден в $PKG/dist" >&2
    exit 1
  fi
  echo "$found"
}

build_channel() {
  local channel="$1" dest="$2" version="$3"
  echo "==> Сборка канала '$channel' (версия $version) → $dest"
  rm -rf "$PKG/dist"
  (cd "$PKG" && OPENCODE_CHANNEL="$channel" OPENCODE_VERSION="$version" bun run script/build.ts --single)
  local bin
  bin="$(find_binary)"
  mkdir -p "$dest"
  cp -f "$bin" "$dest/opencode"
  chmod +x "$dest/opencode"
  echo "    готово: $dest/opencode ($(du -h "$dest/opencode" | cut -f1))"
}

main() {
  local version
  version="$(fork_version)"
  echo "Версия сборки: $version"
  case "${1:-all}" in
    prod) build_channel latest "$OUT/prod" "$version" ;;
    dev)  build_channel dev    "$OUT/dev"  "$version" ;;
    all)
      build_channel latest "$OUT/prod" "$version"
      build_channel dev    "$OUT/dev"  "$version"
      ;;
    -h|--help|help) usage ;;
    *) echo "Неизвестный аргумент: $1" >&2; usage; exit 1 ;;
  esac
}

main "$@"
