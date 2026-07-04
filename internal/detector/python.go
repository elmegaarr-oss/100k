package detector

import (
	"os/exec"
	"strings"
)

type PythonDetector struct{}

func init() { Register(PythonDetector{}) }
func (PythonDetector) Name() string { return "Python" }

func (PythonDetector) Detect() ([]Info, error) {
	path, err := exec.LookPath("python3")
	if err != nil {
		path, err = exec.LookPath("python")
		if err != nil {
			return nil, nil
		}
	}
	out, err := exec.Command(path, "--version").Output()
	if err != nil {
		// python --version выводит в stderr, ловим оба
		out, err = exec.Command(path, "--version").CombinedOutput()
		if err != nil {
			return nil, nil
		}
	}
	version := strings.TrimSpace(string(out))
	// typical: "Python 3.12.3"
	version = strings.TrimPrefix(version, "Python ")
	return []Info{{Name: "runtime.python", Value: version}}, nil
}
