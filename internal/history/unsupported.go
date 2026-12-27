//go:build !darwin || !cgo

package history

import "errors"

const supported = false

func open(string, bool) (storage, error) {
	return nil, errors.New("SQLite recordings require the macOS build with cgo")
}
