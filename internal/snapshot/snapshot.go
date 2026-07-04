package snapshot

import "time"

type OSInfo struct {
	Name    string `yaml:"name"`
	Version string `yaml:"version,omitempty"`
	Arch    string `yaml:"arch"`
}

type RuntimeInfo struct {
	Name    string `yaml:"name"`
	Version string `yaml:"version"`
	Path    string `yaml:"path,omitempty"`
}

type PkgInfo struct {
	Manager  string `yaml:"manager"`
	Name     string `yaml:"name"`
	Version  string `yaml:"version"`
}

type PortInfo struct {
	Port     uint32 `yaml:"port"`
	Protocol string `yaml:"protocol"` // tcp/udp
	Process  string `yaml:"process,omitempty"`
	PID      int32  `yaml:"pid,omitempty"`
}

type FileInfo struct {
	Path   string `yaml:"path"`
	SHA256 string `yaml:"sha256"`
}

type Snapshot struct {
	Version     string            `yaml:"version"`
	GeneratedAt time.Time         `yaml:"generated_at"`
	OS          OSInfo            `yaml:"os"`
	Runtimes    []RuntimeInfo     `yaml:"runtimes"`
	SystemPkgs  []PkgInfo         `yaml:"system_packages,omitempty"`
	Ports       []PortInfo        `yaml:"ports,omitempty"`
	EnvVars     map[string]string `yaml:"env_vars,omitempty"`
	ConfigFiles []FileInfo        `yaml:"config_files,omitempty"`
}
