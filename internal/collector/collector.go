package collector

import (
	"fmt"
	"strings"
	"time"

	"github.com/elmegaarr-oss/envsnap/internal/detector"
	"github.com/elmegaarr-oss/envsnap/internal/snapshot"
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
				parts := strings.Split(info.Name, ".")
				if len(parts) == 3 {
					proto := parts[1]
					var portNum uint32
					fmt.Sscanf(parts[2], "%d", &portNum)
					// value: "postgres (PID 1234)"
					procPid := info.Value
					procName := ""
					pid := int32(0)
					if idx := strings.Index(procPid, "("); idx != -1 {
						procName = strings.TrimSpace(procPid[:idx])
						rest := procPid[idx+1:]
						if strings.HasPrefix(rest, "PID ") {
							fmt.Sscanf(rest, "PID %d)", &pid)
						}
					}
					snap.Ports = append(snap.Ports, snapshot.PortInfo{
						Port:     portNum,
						Protocol: proto,
						Process:  procName,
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
