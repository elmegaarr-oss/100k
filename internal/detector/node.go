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
