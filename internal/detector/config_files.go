package detector

import (
	"crypto/sha256"
	"fmt"
	"io"
	"os"
	"path/filepath"
	"strings"
)

type ConfigFilesDetector struct {
	Dir string
}

func init() { Register(&ConfigFilesDetector{Dir: "."}) }
func (c *ConfigFilesDetector) Name() string { return "Project Config Files" }

var knownConfigs = []string{
	".env", ".env.local", ".env.example",
	"docker-compose.yml", "docker-compose.yaml", "Dockerfile",
	".tool-versions", ".nvmrc", ".python-version",
	"go.mod", "Cargo.toml", "package.json", "requirements.txt",
	"Makefile", "CMakeLists.txt",
}

func (c *ConfigFilesDetector) Detect() ([]Info, error) {
	var results []Info
	for _, pattern := range knownConfigs {
		path := filepath.Join(c.Dir, pattern)
		if info, err := os.Stat(path); err == nil && !info.IsDir() {
			hash, err := fileHash(path)
			if err != nil {
				continue
			}
			results = append(results, Info{
				Name:  "config.file." + strings.TrimPrefix(pattern, "."),
				Value: hash,
			})
		}
	}
	return results, nil
}

func fileHash(path string) (string, error) {
	f, err := os.Open(path)
	if err != nil {
		return "", err
	}
	defer f.Close()
	h := sha256.New()
	if _, err := io.Copy(h, f); err != nil {
		return "", err
	}
	return fmt.Sprintf("%x", h.Sum(nil)), nil
}
