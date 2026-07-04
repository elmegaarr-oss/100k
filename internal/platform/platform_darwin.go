//go:build darwin

package platform

type DarwinPlatform struct{}

func (p DarwinPlatform) GetOS() string {
	return "darwin"
}
