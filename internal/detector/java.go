package detector

import (
	"os/exec"
	"strings"
)

type JavaDetector struct{}

func init() { Register(JavaDetector{}) }
func (JavaDetector) Name() string { return "Java" }

func (JavaDetector) Detect() ([]Info, error) {
	path, err := exec.LookPath("java")
	if err != nil {
		return nil, nil
	}
	out, err := exec.Command(path, "-version").CombinedOutput()
	if err != nil {
		return nil, nil
	}
	// java -version пишет в stderr, мы уже объединили
	lines := strings.Split(string(out), "\n")
	version := ""
	for _, line := range lines {
		if strings.Contains(line, "version") {
			parts := strings.Split(line, "\"")
			if len(parts) >= 2 {
				version = parts[1]
			}
			break
		}
	}
	return []Info{{Name: "runtime.java", Value: version}}, nil
}
