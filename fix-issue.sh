#!/usr/bin/env bash
set -eo pipefail

echo "🔧 Исправляю баги MVP..."

# --- Исправленный детектор Go (универсальный парсинг) ---
cat > internal/detector/go_runtime.go <<'EOF'
package detector

import (
	"os/exec"
	"strings"
)

type GoDetector struct{}

func init() { Register(GoDetector{}) }
func (GoDetector) Name() string { return "Go" }

func (GoDetector) Detect() ([]Info, error) {
	path, err := exec.LookPath("go")
	if err != nil {
		return nil, nil
	}
	out, err := exec.Command(path, "version").CombinedOutput()
	if err != nil {
		return nil, nil
	}
	// Вывод: "go version go1.22.0 windows/amd64"
	// Ищем "go" и следующую за ним версию
	fields := strings.Fields(string(out))
	for i, f := range fields {
		if strings.HasPrefix(f, "go") && i+1 < len(fields) {
			// f может быть "go1.22.0"
			version := strings.TrimPrefix(f, "go")
			if version != f {
				return []Info{{Name: "runtime.go", Value: version}}, nil
			}
		}
	}
	return []Info{{Name: "runtime.go", Value: "unknown"}}, nil
}
EOF

# --- Исправленный портовый детектор (правильный протокол + фильтрация) ---
cat > internal/detector/ports.go <<'EOF'
package detector

import (
	"fmt"
	"strings"

	"github.com/shirou/gopsutil/v4/net"
	"github.com/shirou/gopsutil/v4/process"
)

type PortsDetector struct{}

func init() { Register(PortsDetector{}) }
func (PortsDetector) Name() string { return "Listening Ports" }

func (PortsDetector) Detect() ([]Info, error) {
	conns, err := net.Connections("all")
	if err != nil {
		return nil, fmt.Errorf("ports: %w", err)
	}
	seen := map[uint32]bool{}
	var results []Info
	for _, c := range conns {
		if c.Status != "LISTEN" {
			continue
		}
		port := c.Laddr.Port
		proto := netProtocolString(c.Type)

		// Фильтр: пропускаем системные порты (обычно до 1024) и порты без процессов (PID=0)
		if port <= 1024 {
			continue
		}
		if c.Pid == 0 {
			continue
		}
		if seen[port] {
			continue
		}
		seen[port] = true

		procName := ""
		if p, err := process.NewProcess(c.Pid); err == nil {
			if name, err := p.Name(); err == nil {
				procName = strings.TrimSuffix(name, ".exe") // Windows
			}
		}
		// если имя всё равно пустое, пропустим
		if procName == "" {
			continue
		}

		results = append(results, Info{
			Name:  fmt.Sprintf("port.%s.%d", proto, port),
			Value: fmt.Sprintf("%s (PID %d)", procName, c.Pid),
		})
	}
	return results, nil
}

func netProtocolString(t uint32) string {
	// syscall константы: TCP=6, UDP=17
	switch t {
	case 6:
		return "tcp"
	case 17:
		return "udp"
	default:
		return fmt.Sprintf("%d", t)
	}
}
EOF

# --- Обновлённый коллектор (добавим fmt, strings) ---
# Сначала убедимся, что импорты на месте, а затем заменим тело
cat > internal/collector/collector.go <<'EOF'
package collector

import (
	"fmt"
	"strings"
	"time"

	"${MODULE:-github.com/elmegaarr-oss/envsnap}/internal/detector"
	"${MODULE:-github.com/elmegaarr-oss/envsnap}/internal/snapshot"
)

func Collect() (*snapshot.Snapshot, error) {
	snap := &snapshot.Snapshot{
		Version:     "1.0",
		GeneratedAt: time.Now(),
		EnvVars:     make(map[string]string),
	}

	for _, d := range detector.All() {
		infos, err := d.Detect()
		if err != nil {
			return nil, err
		}
		for _, info := range infos {
			switch {
			case info.Name == "os.name":
				snap.OS.Name = info.Value
			case info.Name == "os.arch":
				snap.OS.Arch = info.Value
			case strings.HasPrefix(info.Name, "runtime."):
				lang := strings.TrimPrefix(info.Name, "runtime.")
				snap.Runtimes = append(snap.Runtimes, snapshot.RuntimeInfo{
					Name:    lang,
					Version: info.Value,
				})
			case info.Name == "system.packages.raw":
				// парсить не будем в первой версии
			case strings.HasPrefix(info.Name, "port."):
				parts := strings.Split(info.Name, ".")
				if len(parts) == 3 {
					proto := parts[1]
					var portNum uint32
					fmt.Sscanf(parts[2], "%d", &portNum)
					// value: "postgres (PID 1234)"
					procPid := info.Value
					procName := ""
					pid := int32(0)
					if idx := strings.Index(procPid, "("); idx != -1 {
						procName = strings.TrimSpace(procPid[:idx])
						rest := procPid[idx+1:]
						if strings.HasPrefix(rest, "PID ") {
							fmt.Sscanf(rest, "PID %d)", &pid)
						}
					}
					snap.Ports = append(snap.Ports, snapshot.PortInfo{
						Port:     portNum,
						Protocol: proto,
						Process:  procName,
						PID:      pid,
					})
				}
			case strings.HasPrefix(info.Name, "env."):
				key := strings.TrimPrefix(info.Name, "env.")
				snap.EnvVars[key] = info.Value
			case strings.HasPrefix(info.Name, "config.file."):
				filename := strings.TrimPrefix(info.Name, "config.file.")
				snap.ConfigFiles = append(snap.ConfigFiles, snapshot.FileInfo{
					Path:   filename,
					SHA256: info.Value,
				})
			}
		}
	}
	return snap, nil
}
EOF

# --- capture.go: уберём заглушку allEnv и сделаем чистый вид ---
cat > cmd/capture.go <<'EOF'
package cmd

import (
	"fmt"

	"${MODULE:-github.com/elmegaarr-oss/envsnap}/internal/collector"
	"${MODULE:-github.com/elmegaarr-oss/envsnap}/internal/lockfile"
	"github.com/spf13/cobra"
)

var (
	outputFile string
)

var captureCmd = &cobra.Command{
	Use:   "capture",
	Short: "Снять снепшот окружения и сохранить в envsnap.lock",
	RunE: func(cmd *cobra.Command, args []string) error {
		snap, err := collector.Collect()
		if err != nil {
			return fmt.Errorf("collect: %w", err)
		}

		out := outputFile
		if out == "" {
			out = "envsnap.lock"
		}
		if err := lockfile.Save(out, snap); err != nil {
			return fmt.Errorf("save lockfile: %w", err)
		}
		fmt.Printf("✅ Снепшот сохранён в %s\n", out)
		fmt.Printf("   Рантаймов: %d, портов: %d, конфигов: %d\n",
			len(snap.Runtimes), len(snap.Ports), len(snap.ConfigFiles))
		return nil
	},
}

func init() {
	captureCmd.Flags().StringVarP(&outputFile, "output", "o", "envsnap.lock", "путь к выходному файлу")
	rootCmd.AddCommand(captureCmd)
}
EOF

echo ""
echo "✅ Исправления применены."
echo "Теперь выполни:"
echo "  go run ./cmd/envsnap capture"