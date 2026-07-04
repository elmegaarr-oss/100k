//go:build linux

package platform

type LinuxPlatform struct{}

func (p LinuxPlatform) GetOS() string {
	return "linux"
}
