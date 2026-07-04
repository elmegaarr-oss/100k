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
