package lockfile

import (
	"os"

	"github.com/elmegaarr-oss/envsnap/internal/snapshot"
	"gopkg.in/yaml.v3"
)

func Save(path string, snap *snapshot.Snapshot) error {
	f, err := os.Create(path)
	if err != nil {
		return err
	}
	defer f.Close()
	enc := yaml.NewEncoder(f)
	enc.SetIndent(2)
	return enc.Encode(snap)
}

func Load(path string) (*snapshot.Snapshot, error) {
	f, err := os.Open(path)
	if err != nil {
		return nil, err
	}
	defer f.Close()
	var snap snapshot.Snapshot
	dec := yaml.NewDecoder(f)
	if err := dec.Decode(&snap); err != nil {
		return nil, err
	}
	return &snap, nil
}
