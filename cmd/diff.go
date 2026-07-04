package cmd

import (
	"fmt"

	"github.com/elmegaarr-oss/envsnap/internal/lockfile"
	"github.com/elmegaarr-oss/envsnap/internal/snapshot"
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
