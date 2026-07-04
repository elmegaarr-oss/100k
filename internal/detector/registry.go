package detector

var registry []Detector

// Register добавляет детектор в глобальный список.
func Register(d Detector) {
	registry = append(registry, d)
}

// All возвращает все зарегистрированные детекторы.
func All() []Detector {
	return registry
}
