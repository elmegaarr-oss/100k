package detector

// Info описывает одну найденную единицу окружения.
type Info struct {
	Name  string
	Value string // для простоты строковое представление, потом можно interface{}
}

// Detector интерфейс для всех детекторов.
type Detector interface {
	Name() string
	Detect() ([]Info, error)
}
