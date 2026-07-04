package cmd

import (
	"fmt"

	"github.com/elmegaarr-oss/envsnap/internal/collector"
	"github.com/elmegaarr-oss/envsnap/internal/lockfile"
	"github.com/spf13/cobra"
)

var (
	outputFile string
)

var captureCmd = &cobra.Command{
	Use:   "capture",
	Short: "Снять снепшот окружения и сохранить в envsnap.lock",
	RunE: func(cmd *cobra.Command, args []string) error {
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
	rootCmd.AddCommand(captureCmd)
}
