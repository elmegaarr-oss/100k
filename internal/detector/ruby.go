package detector

import (
	"os/exec"
	"strings"
)

type RubyDetector struct{}

func init() { Register(RubyDetector{}) }
func (RubyDetector) Name() string { return "Ruby" }

func (RubyDetector) Detect() ([]Info, error) {
	path, err := exec.LookPath("ruby")
	if err != nil {
		return nil, nil
	}
	out, err := exec.Command(path, "--version").Output()
	if err != nil {
		return nil, nil
	}
	version := strings.TrimSpace(string(out))
	// "ruby 3.3.1 (2024-04-23 revision c56cd86388) [x86_64-linux]"
	if i := strings.Index(version, " "); i != -1 {
		version = version[i+1:]
		if j := strings.Index(version, " "); j != -1 {
			version = version[:j]
		}
	}
	return []Info{{Name: "runtime.ruby", Value: version}}, nil
}
