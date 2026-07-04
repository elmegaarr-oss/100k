//go:build windows

package platform

type WindowsPlatform struct{}

func (p WindowsPlatform) GetOS() string {
	return "windows"
}
