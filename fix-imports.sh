#!/usr/bin/env bash
set -euo pipefail

OLD_MODULE="github.com/YOUR_USERNAME/envsnap"
NEW_MODULE="github.com/elmegaarr-oss/envsnap"  # ← твой реальный путь

echo "🔎 Заменяю '${OLD_MODULE}' → '${NEW_MODULE}' во всех .go файлах..."

# Найти все .go файлы и заменить строку
find . -type f -name "*.go" -print0 | while IFS= read -r -d '' file; do
    if grep -q "$OLD_MODULE" "$file"; then
        echo "  ✔ $file"
        # Используем sed с запасным расширением .bak для совместимости с macOS/Linux
        sed -i.bak "s|${OLD_MODULE}|${NEW_MODULE}|g" "$file"
        rm -f "${file}.bak"
    fi
done

echo ""
echo "🧹 Выполняю 'go mod tidy'..."
go mod tidy

echo ""
echo "✅ Готово! Теперь можно запустить: go run . capture"