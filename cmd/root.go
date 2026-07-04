package cmd

import (
	"github.com/spf13/cobra"
)

var rootCmd = &cobra.Command{
	Use:   "envsnap",
	Short: "Capture your dev environment, make it reproducible",
}

func Execute() error {
	return rootCmd.Execute()
}
