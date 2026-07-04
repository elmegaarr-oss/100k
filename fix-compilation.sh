#!/usr/bin/env bash
set -eo pipefail

echo "🩹 Исправляю ошибки компиляции..."

# 1. ports.go: убрать "strings", переписать protocolString
cat > internal/detector/ports.go <<'EOF'
package detector

import (
	"fmt"
	"strconv"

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
		if seen[c.Laddr.Port] {
			continue
		}
		seen[c.Laddr.Port] = true

		procName := ""
		if c.Pid != 0 {
			if p, err := process.NewProcess(c.Pid); err == nil {
				if name, err := p.Name(); err == nil {
					procName = name
				}
			}
		}
		results = append(results, Info{
			Name:  fmt.Sprintf("port.%s.%d", netProtocolString(c.Type), c.Laddr.Port),
			Value: fmt.Sprintf("%s (PID %d)", procName, c.Pid),
		})
	}
	return results, nil
}

// netProtocolString преобразует uint32 (syscall протокол) в "tcp"/"udp"
func netProtocolString(t uint32) string {
	switch t {
	case 6: // syscall.IPPROTO_TCP
		return "tcp"
	case 17: // syscall.IPPROTO_UDP
		return "udp"
	default:
		return strconv.Itoa(int(t))
	}
}
EOF

# 2. system_packages.go: убрать "strings"
cat > internal/detector/system_packages.go <<'EOF'
package detector

import (
	"fmt"
	"os/exec"
	"runtime"
)

type SystemPackagesDetector struct{}

func init() { Register(SystemPackagesDetector{}) }
func (SystemPackagesDetector) Name() string { return "System Packages" }

func (SystemPackagesDetector) Detect() ([]Info, error) {
	var cmd *exec.Cmd
	switch runtime.GOOS {
	case "linux":
		if path, err := exec.LookPath("dpkg-query"); err == nil {
			cmd = exec.Command(path, "-l")
		} else if path, err := exec.LookPath("rpm"); err == nil {
			cmd = exec.Command(path, "-qa", "--queryformat", "%{NAME} %{VERSION}\n")
		} else if path, err := exec.LookPath("apk"); err == nil {
			cmd = exec.Command(path, "info", "-v")
		}
	case "darwin":
		if path, err := exec.LookPath("brew"); err == nil {
			cmd = exec.Command(path, "list", "--versions")
		}
	case "windows":
		if path, err := exec.LookPath("winget"); err == nil {
			cmd = exec.Command(path, "list")
		} else if path, err := exec.LookPath("choco"); err == nil {
			cmd = exec.Command(path, "list", "--local-only")
		}
	}
	if cmd == nil {
		return nil, nil
	}
	out, err := cmd.Output()
	if err != nil {
		return nil, fmt.Errorf("system packages: %w", err)
	}
	return []Info{{Name: "system.packages.raw", Value: string(out)}}, nil
}
EOF

# 3. collector.go: добавить импорт "fmt" и "strings", если не хватает
# Проверим текущий collector.go и допишем недостающие импорты
if ! grep -q '"fmt"' internal/collector/collector.go; then
    # Добавим "fmt" в импорт перед "time"
    sed -i.bak 's/import (/import (\n\t"fmt"/' internal/collector/collector.go
    rm -f internal/collector/collector.go.bak
fi
if ! grep -q '"strings"' internal/collector/collector.go; then
    # Добавим "strings" в импорт
    sed -i.bak 's/import (/import (\n\t"strings"/' internal/collector/collector.go
    rm -f internal/collector/collector.go.bak
fi

# 4. capture.go: убрать битую строку с import и убрать пустую заглушку allEnv
cat > cmd/capture.go <<EOF
package cmd

import (
	"fmt"

	"${MODULE:-github.com/elmegaarr-oss/envsnap}/internal/collector"
	"${MODULE:-github.com/elmegaarr-oss/envsnap}/internal/lockfile"
	"github.com/spf13/cobra"
)

var (
	outputFile string
	allEnv     bool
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
	captureCmd.Flags().BoolVar(&allEnv, "all-env", false, "сохранять все переменные окружения")
	rootCmd.AddCommand(captureCmd)
}
EOF

echo "✅ Исправления применены."
echo "Теперь выполни:"
echo "  go mod tidy"
echo "  go run ./cmd/envsnap capture"