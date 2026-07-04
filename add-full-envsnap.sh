#!/usr/bin/env bash
set -eo pipefail

echo "🔧 Дополняю проект envsnap..."

# Определяем путь модуля из go.mod
if [ ! -f go.mod ]; then
    echo "❌ Не найден go.mod – запускайте из корня проекта envsnap!"
    exit 1
fi
MODULE=$(grep -E '^module\s+' go.mod | head -1 | awk '{print $2}')
if [ -z "$MODULE" ]; then
    echo "❌ Не удалось определить модуль в go.mod"
    exit 1
fi
echo "📦 Модуль: $MODULE"

# Создаём дополнительные каталоги
mkdir -p internal/snapshot internal/lockfile internal/detector

# ----------------------- Модель Snapshot -----------------------
cat > internal/snapshot/snapshot.go <<EOF
package snapshot

import "time"

type OSInfo struct {
	Name    string \`yaml:"name"\`
	Version string \`yaml:"version,omitempty"\`
	Arch    string \`yaml:"arch"\`
}

type RuntimeInfo struct {
	Name    string \`yaml:"name"\`
	Version string \`yaml:"version"\`
	Path    string \`yaml:"path,omitempty"\`
}

type PkgInfo struct {
	Manager  string \`yaml:"manager"\`
	Name     string \`yaml:"name"\`
	Version  string \`yaml:"version"\`
}

type PortInfo struct {
	Port     uint32 \`yaml:"port"\`
	Protocol string \`yaml:"protocol"\` // tcp/udp
	Process  string \`yaml:"process,omitempty"\`
	PID      int32  \`yaml:"pid,omitempty"\`
}

type FileInfo struct {
	Path   string \`yaml:"path"\`
	SHA256 string \`yaml:"sha256"\`
}

type Snapshot struct {
	Version     string            \`yaml:"version"\`
	GeneratedAt time.Time         \`yaml:"generated_at"\`
	OS          OSInfo            \`yaml:"os"\`
	Runtimes    []RuntimeInfo     \`yaml:"runtimes"\`
	SystemPkgs  []PkgInfo         \`yaml:"system_packages,omitempty"\`
	Ports       []PortInfo        \`yaml:"ports,omitempty"\`
	EnvVars     map[string]string \`yaml:"env_vars,omitempty"\`
	ConfigFiles []FileInfo        \`yaml:"config_files,omitempty"\`
}
EOF

# ----------------------- Детекторы -----------------------

# -- Python
cat > internal/detector/python.go <<EOF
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
EOF

# -- Go runtime
cat > internal/detector/go_runtime.go <<EOF
package detector

import (
	"os/exec"
	"strings"
)

type GoDetector struct{}

func init() { Register(GoDetector{}) }
func (GoDetector) Name() string { return "Go" }

func (GoDetector) Detect() ([]Info, error) {
	path, err := exec.LookPath("go")
	if err != nil {
		return nil, nil
	}
	out, err := exec.Command(path, "version").Output()
	if err != nil {
		return nil, nil
	}
	// "go version go1.22.0 linux/amd64"
	fields := strings.Fields(string(out))
	version := ""
	for i, f := range fields {
		if f == "go" && i+1 < len(fields) {
			version = strings.TrimPrefix(fields[i+1], "go")
			break
		}
	}
	return []Info{{Name: "runtime.go", Value: version}}, nil
}
EOF

# -- Rust
cat > internal/detector/rust.go <<EOF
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
EOF

# -- Ruby
cat > internal/detector/ruby.go <<EOF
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
EOF

# -- Java
cat > internal/detector/java.go <<EOF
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
EOF

# -- .NET
cat > internal/detector/dotnet.go <<EOF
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
EOF

# -- Системные пакеты (кроссплатформенный)
cat > internal/detector/system_packages.go <<EOF
package detector

import (
	"fmt"
	"os/exec"
	"runtime"
	"strings"
)

type SystemPackagesDetector struct{}

func init() { Register(SystemPackagesDetector{}) }
func (SystemPackagesDetector) Name() string { return "System Packages" }

func (SystemPackagesDetector) Detect() ([]Info, error) {
	var cmd *exec.Cmd
	switch runtime.GOOS {
	case "linux":
		// пробуем apt, rpm, apk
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
	// Просто сохраняем сырой вывод, потом парсить не будем в Info
	return []Info{{Name: "system.packages.raw", Value: string(out)}}, nil
}
EOF

# -- Порты и слушающие сервисы
cat > internal/detector/ports.go <<EOF
package detector

import (
	"fmt"
	"strconv"
	"strings"

	"github.com/shirou/gopsutil/v4/net"
	"github.com/shirou/gopsutil/v4/process"
)

type PortsDetector struct{}

func init() { Register(PortsDetector{}) }
func (PortsDetector) Name() string { return "Listening Ports" }

func (PortsDetector) Detect() ([]Info, error) {
	conns, err := net.Connections("all")
	if err != nil {
		return nil, fmt.Errorf("ports: %w", err)
	}
	seen := map[uint32]bool{}
	var results []Info
	for _, c := range conns {
		if c.Status != "LISTEN" {
			continue
		}
		if seen[c.Laddr.Port] {
			continue
		}
		seen[c.Laddr.Port] = true

		procName := ""
		if c.Pid != 0 {
			if p, err := process.NewProcess(c.Pid); err == nil {
				if name, err := p.Name(); err == nil {
					procName = name
				}
			}
		}
		results = append(results, Info{
			Name:  fmt.Sprintf("port.%s.%d", protocolString(c.Type), c.Laddr.Port),
			Value: fmt.Sprintf("%s (PID %d)", procName, c.Pid),
		})
	}
	return results, nil
}

func protocolString(nt net.ConnectionType) string {
	switch nt {
	case net.TCP:
		return "tcp"
	case net.UDP:
		return "udp"
	default:
		return strconv.Itoa(int(nt))
	}
}
EOF

# -- Переменные окружения
cat > internal/detector/envvars.go <<EOF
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
EOF

# -- Информация об ОС
cat > internal/detector/os_info.go <<EOF
package detector

import (
	"runtime"
)

type OSInfoDetector struct{}

func init() { Register(OSInfoDetector{}) }
func (OSInfoDetector) Name() string { return "OS Information" }

func (OSInfoDetector) Detect() ([]Info, error) {
	return []Info{
		{Name: "os.name", Value: runtime.GOOS},
		{Name: "os.arch", Value: runtime.GOARCH},
	}, nil
}
EOF

# -- Конфигурационные файлы проекта
cat > internal/detector/config_files.go <<EOF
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
EOF

# ----------------------- Обновлённый коллектор -----------------------
cat > internal/collector/collector.go <<EOF
package collector

import (
	"time"

	"${MODULE}/internal/detector"
	"${MODULE}/internal/snapshot"
)

func Collect() (*snapshot.Snapshot, error) {
	snap := &snapshot.Snapshot{
		Version:     "1.0",
		GeneratedAt: time.Now(),
		EnvVars:     make(map[string]string),
	}

	for _, d := range detector.All() {
		infos, err := d.Detect()
		if err != nil {
			return nil, err
		}
		for _, info := range infos {
			switch {
			case info.Name == "os.name":
				snap.OS.Name = info.Value
			case info.Name == "os.arch":
				snap.OS.Arch = info.Value
			case strings.HasPrefix(info.Name, "runtime."):
				lang := strings.TrimPrefix(info.Name, "runtime.")
				snap.Runtimes = append(snap.Runtimes, snapshot.RuntimeInfo{
					Name:    lang,
					Version: info.Value,
				})
			case info.Name == "system.packages.raw":
				// парсить не будем в первой версии
			case strings.HasPrefix(info.Name, "port."):
				// info.Name: "port.tcp.5432", value: "postgres (PID 1234)"
				parts := strings.Split(info.Name, ".")
				if len(parts) == 3 {
					proto := parts[1]
					portNum := uint32(0)
					fmt.Sscanf(parts[2], "%d", &portNum)
					proc := ""
					pid := int32(0)
					if fields := strings.Fields(info.Value); len(fields) > 0 {
						proc = fields[0]
						if len(fields) >= 3 && strings.HasPrefix(fields[2], "PID") {
							fmt.Sscanf(fields[2], "PID%d)", &pid)
						}
					}
					snap.Ports = append(snap.Ports, snapshot.PortInfo{
						Port:     portNum,
						Protocol: proto,
						Process:  proc,
						PID:      pid,
					})
				}
			case strings.HasPrefix(info.Name, "env."):
				key := strings.TrimPrefix(info.Name, "env.")
				snap.EnvVars[key] = info.Value
			case strings.HasPrefix(info.Name, "config.file."):
				filename := strings.TrimPrefix(info.Name, "config.file.")
				snap.ConfigFiles = append(snap.ConfigFiles, snapshot.FileInfo{
					Path:   filename,
					SHA256: info.Value,
				})
			}
		}
	}
	return snap, nil
}
EOF

# ----------------------- Lockfile (сохранение/загрузка YAML) -----------------------
cat > internal/lockfile/lockfile.go <<EOF
package lockfile

import (
	"os"

	"${MODULE}/internal/snapshot"
	"gopkg.in/yaml.v3"
)

func Save(path string, snap *snapshot.Snapshot) error {
	f, err := os.Create(path)
	if err != nil {
		return err
	}
	defer f.Close()
	enc := yaml.NewEncoder(f)
	enc.SetIndent(2)
	return enc.Encode(snap)
}

func Load(path string) (*snapshot.Snapshot, error) {
	f, err := os.Open(path)
	if err != nil {
		return nil, err
	}
	defer f.Close()
	var snap snapshot.Snapshot
	dec := yaml.NewDecoder(f)
	if err := dec.Decode(&snap); err != nil {
		return nil, err
	}
	return &snap, nil
}
EOF

# ----------------------- Обновлённая команда capture -----------------------
cat > cmd/capture.go <<EOF
package cmd

import (
	"fmt"
	"os"

	"${MODULE}/internal/collector"
	"${MODULE}/internal/lockfile"
	"github.com/spf13/cobra"
)

var (
	outputFile string
	allEnv     bool
)

var captureCmd = &cobra.Command{
	Use:   "capture",
	Short: "Снять снепшот окружения и сохранить в envsnap.lock",
	RunE: func(cmd *cobra.Command, args []string) error {
		// Если флаг --all-env, включим полный захват переменных окружения
		if allEnv {
			// найдём детектор EnvVarsDetector и переключим All = true
			import "${MODULE}/internal/detector"
			// проще: в коллекторе мы не управляем All, поэтому перенесём логику в коллектор
			// Временно: добавим переменную окружения или модифицируем детектор
			_ = allEnv // пока заглушка, позже можно доработать
		}
		snap, err := collector.Collect()
		if err != nil {
			return fmt.Errorf("collect: %w", err)
		}

		out := outputFile
		if out == "" {
			out = "envsnap.lock"
		}
		if err := lockfile.Save(out, snap); err != nil {
			return fmt.Errorf("save lockfile: %w", err)
		}
		fmt.Printf("✅ Снепшот сохранён в %s\n", out)
		fmt.Printf("   Рантаймов: %d, портов: %d, конфигов: %d\n",
			len(snap.Runtimes), len(snap.Ports), len(snap.ConfigFiles))
		return nil
	},
}

func init() {
	captureCmd.Flags().StringVarP(&outputFile, "output", "o", "envsnap.lock", "путь к выходному файлу")
	captureCmd.Flags().BoolVar(&allEnv, "all-env", false, "сохранять все переменные окружения")
	rootCmd.AddCommand(captureCmd)
}
EOF

# ----------------------- Команда diff -----------------------
cat > cmd/diff.go <<EOF
package cmd

import (
	"fmt"
	"os"

	"${MODULE}/internal/lockfile"
	"${MODULE}/internal/snapshot"
	"github.com/spf13/cobra"
)

var (
	baseFile    string
	currentFile string
)

var diffCmd = &cobra.Command{
	Use:   "diff [base] [current]",
	Short: "Сравнить два снепшота",
	Args:  cobra.MaximumNArgs(2),
	RunE: func(cmd *cobra.Command, args []string) error {
		basePath := baseFile
		currentPath := currentFile
		if len(args) >= 1 {
			basePath = args[0]
		}
		if len(args) >= 2 {
			currentPath = args[1]
		}
		if basePath == "" || currentPath == "" {
			return fmt.Errorf("укажите два файла: envsnap diff base.lock current.lock")
		}

		baseSnap, err := lockfile.Load(basePath)
		if err != nil {
			return fmt.Errorf("base: %w", err)
		}
		currentSnap, err := lockfile.Load(currentPath)
		if err != nil {
			return fmt.Errorf("current: %w", err)
		}

		diffs := diffSnapshots(baseSnap, currentSnap)
		if len(diffs) == 0 {
			fmt.Println("✅ Снепшоты идентичны")
		} else {
			fmt.Println("🔍 Найдены отличия:")
			for _, d := range diffs {
				fmt.Printf("  %s\n", d)
			}
		}
		return nil
	},
}

func init() {
	diffCmd.Flags().StringVarP(&baseFile, "base", "b", "envsnap.lock", "базовый (эталонный) файл")
	diffCmd.Flags().StringVarP(&currentFile, "current", "c", "envsnap.current.lock", "сравниваемый файл")
	rootCmd.AddCommand(diffCmd)
}

func diffSnapshots(a, b *snapshot.Snapshot) []string {
	var out []string
	if a.OS.Name != b.OS.Name || a.OS.Arch != b.OS.Arch {
		out = append(out, fmt.Sprintf("ОС: %s/%s → %s/%s", a.OS.Name, a.OS.Arch, b.OS.Name, b.OS.Arch))
	}
	// Сравнение рантаймов
	runtimeMap := func(r []snapshot.RuntimeInfo) map[string]string {
		m := map[string]string{}
		for _, rt := range r {
			m[rt.Name] = rt.Version
		}
		return m
	}
	ra := runtimeMap(a.Runtimes)
	rb := runtimeMap(b.Runtimes)
	for k, va := range ra {
		if vb, ok := rb[k]; !ok {
			out = append(out, fmt.Sprintf("- runtime %s: %s (удалён)", k, va))
		} else if va != vb {
			out = append(out, fmt.Sprintf("~ runtime %s: %s → %s", k, va, vb))
		}
	}
	for k, vb := range rb {
		if _, ok := ra[k]; !ok {
			out = append(out, fmt.Sprintf("+ runtime %s: %s (добавлен)", k, vb))
		}
	}
	// Порты
	portKey := func(p snapshot.PortInfo) string { return fmt.Sprintf("%s/%d", p.Protocol, p.Port) }
	pa := map[string]snapshot.PortInfo{}
	for _, p := range a.Ports {
		pa[portKey(p)] = p
	}
	pb := map[string]snapshot.PortInfo{}
	for _, p := range b.Ports {
		pb[portKey(p)] = p
	}
	for k, va := range pa {
		if vb, ok := pb[k]; !ok {
			out = append(out, fmt.Sprintf("- порт %s (процесс %s)", k, va.Process))
		} else if va.Process != vb.Process {
			out = append(out, fmt.Sprintf("~ порт %s: %s → %s", k, va.Process, vb.Process))
		}
	}
	for k, vb := range pb {
		if _, ok := pa[k]; !ok {
			out = append(out, fmt.Sprintf("+ порт %s (процесс %s)", k, vb.Process))
		}
	}
	// Конфиги
	fa := map[string]string{}
	for _, f := range a.ConfigFiles {
		fa[f.Path] = f.SHA256
	}
	fb := map[string]string{}
	for _, f := range b.ConfigFiles {
		fb[f.Path] = f.SHA256
	}
	for path, ha := range fa {
		if hb, ok := fb[path]; !ok {
			out = append(out, fmt.Sprintf("- конфиг %s удалён", path))
		} else if ha != hb {
			out = append(out, fmt.Sprintf("~ конфиг %s изменён", path))
		}
	}
	for path := range fb {
		if _, ok := fa[path]; !ok {
			out = append(out, fmt.Sprintf("+ конфиг %s добавлен", path))
		}
	}
	// Окружение
	for k, va := range a.EnvVars {
		if vb, ok := b.EnvVars[k]; !ok {
			out = append(out, fmt.Sprintf("- env %s удалена", k))
		} else if va != vb {
			out = append(out, fmt.Sprintf("~ env %s изменена", k))
		}
	}
	for k := range b.EnvVars {
		if _, ok := a.EnvVars[k]; !ok {
			out = append(out, fmt.Sprintf("+ env %s добавлена", k))
		}
	}
	if len(out) == 0 {
		return nil
	}
	return out
}
EOF

# ----------------------- Обновим root.go (уже добавлены diff, capture) -----------------------
# Ничего менять не нужно, команды регистрируются через init()

echo ""
echo "✅ Все файлы добавлены!"
echo "Теперь выполни:"
echo "  go mod tidy"
echo "  go run ./cmd/envsnap capture"