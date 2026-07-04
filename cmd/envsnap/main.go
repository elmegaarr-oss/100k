package main

import (
	"fmt"
	"os"

	"github.com/elmegaarr-oss/envsnap/cmd"
)

func main() {
	if err := cmd.Execute(); err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
}
