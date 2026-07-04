package detector

import (
	"os"
	"strings"
)

type EnvVarsDetector struct {
	All bool // true если захватывать всё, иначе фильтруем
}

func init() { Register(&EnvVarsDetector{All: false}) }
func (e *EnvVarsDetector) Name() string { return "Environment Variables" }

func (e *EnvVarsDetector) Detect() ([]Info, error) {
	vars := os.Environ()
	var result []Info
	for _, v := range vars {
		parts := strings.SplitN(v, "=", 2)
		if len(parts) != 2 {
			continue
		}
		key := parts[0]
		val := parts[1]
		if !e.All {
			// Фильтр: оставляем только известные префиксы
			if !isInterestingEnvVar(key) {
				continue
			}
		}
		result = append(result, Info{Name: "env." + key, Value: val})
	}
	return result, nil
}

func isInterestingEnvVar(k string) bool {
	prefixes := []string{
		"PATH", "HOME", "USER", "SHELL", "LANG", "LC_",
		"JAVA_HOME", "GOPATH", "GOROOT", "PYTHON", "NVM",
		"RUST", "CARGO", "ANDROID", "GRADLE", "MAVEN",
		"DOCKER", "KUBERNETES", "NODE", "npm_", "yarn_",
		"SSH_", "AWS_", "AZURE", "GCLOUD", "TF_",
	}
	upper := strings.ToUpper(k)
	for _, p := range prefixes {
		if strings.HasPrefix(upper, p) {
			return true
		}
	}
	return false
}
