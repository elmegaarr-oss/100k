package detector

import (
	"os/exec"
	"strings"
)

type DotnetDetector struct{}

func init() { Register(DotnetDetector{}) }
func (DotnetDetector) Name() string { return ".NET" }

func (DotnetDetector) Detect() ([]Info, error) {
	path, err := exec.LookPath("dotnet")
	if err != nil {
		return nil, nil
	}
	out, err := exec.Command(path, "--version").Output()
	if err != nil {
		return nil, nil
	}
	version := strings.TrimSpace(string(out))
	return []Info{{Name: "runtime.dotnet", Value: version}}, nil
}
