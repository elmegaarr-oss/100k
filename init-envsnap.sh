#!/usr/bin/env bash
set -euo pipefail

PROJECT="envsnap"
MODULE="github.com/elmegaarr-oss/${PROJECT}"  # ← замени на свой GitHub username

echo "🚀 Создаю проект ${PROJECT}..."

# -------------------- Структура папок --------------------
mkdir -p cmd/${PROJECT} internal/detector internal/platform internal/collector .github/workflows

# -------------------- go.mod --------------------
cat > go.mod <<EOF
module ${MODULE}

go 1.22

require (
	github.com/shirou/gopsutil/v4 v4.24.6
	github.com/spf13/cobra v1.8.1
)

require (
	github.com/go-ole/go-ole v1.3.0 // indirect
	github.com/inconshreveable/mousetrap v1.1.0 // indirect
	github.com/lufia/plan9stats v0.0.0-20240513124658-fba389f38bae // indirect
	github.com/power-devops/perfstat v0.0.0-20240221224432-82ca36839d55 // indirect
	github.com/shoenig/go-m1cpu v0.1.6 // indirect
	github.com/spf13/pflag v1.0.5 // indirect
	github.com/tklauser/go-sysconf v0.3.14 // indirect
	github.com/tklauser/numcpus v0.8.0 // indirect
	github.com/yusufpapurcu/wmi v1.2.4 // indirect
	golang.org/x/sys v0.21.0 // indirect
)
EOF

# -------------------- cmd/envsnap/main.go --------------------
cat > cmd/${PROJECT}/main.go <<'EOF'
package main

import (
	"fmt"
	"os"

	"github.com/YOUR_USERNAME/envsnap/cmd"
)

func main() {
	if err := cmd.Execute(); err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
}
EOF

# -------------------- cmd/root.go --------------------
cat > cmd/root.go <<'EOF'
package cmd

import (
	"github.com/spf13/cobra"
)

var rootCmd = &cobra.Command{
	Use:   "envsnap",
	Short: "Capture your dev environment, make it reproducible",
}

func Execute() error {
	return rootCmd.Execute()
}
EOF

# -------------------- cmd/capture.go --------------------
cat > cmd/capture.go <<'EOF'
package cmd

import (
	"fmt"

	"github.com/YOUR_USERNAME/envsnap/internal/collector"
	"github.com/spf13/cobra"
)

var captureCmd = &cobra.Command{
	Use:   "capture",
	Short: "Take a snapshot of the current environment",
	RunE: func(cmd *cobra.Command, args []string) error {
		snap, err := collector.Collect()
		if err != nil {
			return err
		}
		fmt.Printf("Snapshot captured at %s\n", snap.Timestamp)
		for _, info := range snap.Items {
			fmt.Printf("  %s: %v\n", info.Name, info.Value)
		}
		return nil
	},
}

func init() {
	rootCmd.AddCommand(captureCmd)
}
EOF

# -------------------- internal/detector/detector.go --------------------
cat > internal/detector/detector.go <<'EOF'
package detector

// Info описывает одну найденную единицу окружения.
type Info struct {
	Name  string
	Value string // для простоты строковое представление, потом можно interface{}
}

// Detector интерфейс для всех детекторов.
type Detector interface {
	Name() string
	Detect() ([]Info, error)
}
EOF

# -------------------- internal/detector/registry.go --------------------
cat > internal/detector/registry.go <<'EOF'
package detector

var registry []Detector

// Register добавляет детектор в глобальный список.
func Register(d Detector) {
	registry = append(registry, d)
}

// All возвращает все зарегистрированные детекторы.
func All() []Detector {
	return registry
}
EOF

# -------------------- internal/detector/node.go --------------------
cat > internal/detector/node.go <<'EOF'
package detector

import (
	"fmt"
	"os/exec"
	"strings"
)

type NodeDetector struct{}

func init() {
	Register(NodeDetector{})
}

func (n NodeDetector) Name() string {
	return "Node.js"
}

func (n NodeDetector) Detect() ([]Info, error) {
	path, err := exec.LookPath("node")
	if err != nil {
		return nil, nil // не установлен – не ошибка
	}

	cmd := exec.Command(path, "--version")
	out, err := cmd.Output()
	if err != nil {
		return nil, fmt.Errorf("node --version: %w", err)
	}

	version := strings.TrimSpace(string(out))
	return []Info{{Name: "runtime.node", Value: version}}, nil
}
EOF

# -------------------- internal/platform/platform.go --------------------
cat > internal/platform/platform.go <<'EOF'
package platform

type Platform interface {
	GetOS() string
}
EOF

# -------------------- internal/platform/platform_linux.go --------------------
cat > internal/platform/platform_linux.go <<'EOF'
//go:build linux

package platform

type LinuxPlatform struct{}

func (p LinuxPlatform) GetOS() string {
	return "linux"
}
EOF

# -------------------- internal/platform/platform_darwin.go --------------------
cat > internal/platform/platform_darwin.go <<'EOF'
//go:build darwin

package platform

type DarwinPlatform struct{}

func (p DarwinPlatform) GetOS() string {
	return "darwin"
}
EOF

# -------------------- internal/platform/platform_windows.go --------------------
cat > internal/platform/platform_windows.go <<'EOF'
//go:build windows

package platform

type WindowsPlatform struct{}

func (p WindowsPlatform) GetOS() string {
	return "windows"
}
EOF

# -------------------- internal/collector/collector.go --------------------
cat > internal/collector/collector.go <<'EOF'
package collector

import (
	"time"

	"github.com/YOUR_USERNAME/envsnap/internal/detector"
)

type Snapshot struct {
	Timestamp time.Time
	Items     []detector.Info
}

func Collect() (*Snapshot, error) {
	snap := &Snapshot{
		Timestamp: time.Now(),
	}

	for _, d := range detector.All() {
		infos, err := d.Detect()
		if err != nil {
			return nil, err
		}
		snap.Items = append(snap.Items, infos...)
	}

	return snap, nil
}
EOF

# -------------------- .gitignore --------------------
cat > .gitignore <<'EOF'
/envsnap
/vendor/
*.exe
*.test
.envsnap.lock
EOF

# -------------------- .github/workflows/build.yml --------------------
cat > .github/workflows/build.yml <<'EOF'
name: Build and Test

on: [push, pull_request]

jobs:
  build:
    strategy:
      matrix:
        os: [ubuntu-latest, macos-latest, windows-latest]
    runs-on: ${{ matrix.os }}
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-go@v5
        with:
          go-version: '1.22'
      - run: go build ./...
      - run: go test ./...
EOF

# -------------------- README.md --------------------
cat > README.md <<'EOF'
# envsnap

Capture your dev environment, make it reproducible.

**Work in progress** — сейчас умеет находить Node.js. Дальше: все рантаймы, системные пакеты, порты, генераторы devcontainer и Nix.

## Запуск

```bash
go run . capture