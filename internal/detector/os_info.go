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
