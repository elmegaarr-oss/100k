#!/usr/bin/env bash
set -eo pipefail

echo "🔧 Финальные исправления (версия 2)..."

# --- Go-детектор с regexp (без изменений) ---
cat > internal/detector/go_runtime.go <<'EOF'
package detector

import (
	"os/exec"
	"regexp"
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
	re := regexp.MustCompile(`go(\d+\.\d+\.\d+)`)
	m := re.FindStringSubmatch(string(out))
	if len(m) >= 2 {
		return []Info{{Name: "runtime.go", Value: m[1]}}, nil
	}
	return nil, nil
}
EOF

# --- Портовый детектор с правильными протоколами (числа) ---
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
				procName = strings.TrimSuffix(name, ".exe")
			}
		}
		// Пропускаем системный процесс Windows (PID 4 / System)
		if procName == "" || strings.EqualFold(procName, "System") || c.Pid == 4 {
			continue
		}

		// Протокол определяем по числовому значению: 6=TCP, 17=UDP
		proto := "unknown"
		switch c.Type {
		case 6:
			proto = "tcp"
		case 17:
			proto = "udp"
		default:
			proto = fmt.Sprintf("%d", c.Type)
		}

		results = append(results, Info{
			Name:  fmt.Sprintf("port.%s.%d", proto, port),
			Value: fmt.Sprintf("%s (PID %d)", procName, c.Pid),
		})
	}
	return results, nil
}
EOF

echo "✅ Готово. Теперь выполни: go run ./cmd/envsnap capture"