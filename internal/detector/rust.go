package detector

import (
	"os/exec"
	"strings"
)

type RustDetector struct{}

func init() { Register(RustDetector{}) }
func (RustDetector) Name() string { return "Rust" }

func (RustDetector) Detect() ([]Info, error) {
	path, err := exec.LookPath("rustc")
	if err != nil {
		return nil, nil
	}
	out, err := exec.Command(path, "--version").Output()
	if err != nil {
		return nil, nil
	}
	// "rustc 1.78.0 (9b00956e5 2024-04-29)"
	version := strings.TrimSpace(string(out))
	if i := strings.Index(version, " "); i != -1 {
		version = version[i+1:]
	}
	return []Info{{Name: "runtime.rust", Value: version}}, nil
}
