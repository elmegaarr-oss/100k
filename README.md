# envsnap

Захвати своё dev-окружение и сделай его воспроизводимым.

`envsnap` — это кросс-платформенный CLI-инструмент, который **автоматически** собирает информацию о твоём рабочем окружении (рантаймы, порты, переменные окружения, конфигурационные файлы) и сохраняет её в `envsnap.lock`. Дальше этот слепок можно:
- **сравнить** с другим окружением (`diff`)
- **превратить в devcontainer** для VS Code одной командой (`generate`)

---

## 🚀 Быстрый старт

```bash
# Установка (через go install, скоро будет brew)
go install github.com/elmegaarr-oss/envsnap/cmd/envsnap@latest

# Перейди в корень своего проекта
cd my-project

# Сними первый снепшот
envsnap capture

# Сравни два окружения
envsnap diff envsnap.lock envsnap-from-colleague.lock

# Сгенерируй конфигурацию Dev Container
envsnap generate -f devcontainer -o .