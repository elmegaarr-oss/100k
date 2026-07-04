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
