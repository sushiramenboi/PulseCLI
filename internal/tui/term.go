// Package tui implements a keyboard-driven terminal view. Terminal-specific
// control sequences live here, isolated from the sampling and incident code.
package tui

import (
	"bufio"
	"fmt"
	"io"
	"os"
	"strings"
	"syscall"
	"unsafe"
)

func ioctl(fd, op uintptr, value unsafe.Pointer) error {
	_, _, errno := syscall.Syscall(syscall.SYS_IOCTL, fd, op, uintptr(value))
	if errno != 0 {
		return errno
	}
	return nil
}
func Size() (int, int) {
	var size [4]uint16
	if ioctl(os.Stdout.Fd(), syscall.TIOCGWINSZ, unsafe.Pointer(&size)) != nil || size[0] == 0 || size[1] == 0 {
		return 96, 28
	}
	return min(int(size[1]), 200), min(int(size[0]), 100)
}
func Interactive() bool {
	var a syscall.Termios
	return ioctl(os.Stdin.Fd(), getAttr, unsafe.Pointer(&a)) == nil && ioctl(os.Stdout.Fd(), getAttr, unsafe.Pointer(&a)) == nil && os.Getenv("TERM") != "dumb"
}

type Screen struct {
	old   syscall.Termios
	lines []string
}

func Open() (*Screen, error) {
	s := new(Screen)
	if err := ioctl(os.Stdin.Fd(), getAttr, unsafe.Pointer(&s.old)); err != nil {
		return nil, err
	}
	raw := s.old
	raw.Lflag &^= syscall.ECHO | syscall.ICANON | syscall.ISIG | syscall.IEXTEN
	raw.Iflag &^= syscall.IXON | syscall.ICRNL
	raw.Cc[syscall.VMIN] = 1
	raw.Cc[syscall.VTIME] = 0
	if err := ioctl(os.Stdin.Fd(), setAttr, unsafe.Pointer(&raw)); err != nil {
		return nil, err
	}
	fmt.Print("\x1b[?1049h\x1b[?25l\x1b[2J")
	return s, nil
}
func (s *Screen) Close() {
	ioctl(os.Stdin.Fd(), setAttr, unsafe.Pointer(&s.old))
	fmt.Print("\x1b[0m\x1b[?25h\x1b[?1049l")
}
func (s *Screen) Draw(lines []string) {
	var b strings.Builder
	if len(s.lines) != len(lines) {
		b.WriteString("\x1b[2J")
		s.lines = nil
	}
	for i, l := range lines {
		if i < len(s.lines) && s.lines[i] == l {
			continue
		}
		fmt.Fprintf(&b, "\x1b[%d;1H%s\x1b[K", i+1, l)
	}
	if b.Len() > 0 {
		io.WriteString(os.Stdout, b.String())
	}
	s.lines = lines
}

// Decode fragmented escape sequences without delaying ordinary input.
func Keys(in io.Reader, out chan<- string) {
	defer close(out)
	r := bufio.NewReader(in)
	for {
		x, _, err := r.ReadRune()
		if err != nil {
			return
		}
		key := string(x)
		if x == 27 {
			key = "esc"
			if r.Buffered() > 0 {
				next, _ := r.Peek(1)
				if next[0] == '[' || next[0] == 'O' {
					r.ReadByte()
					for i := 0; i < 12; i++ {
						c, err := r.ReadByte()
						if err != nil {
							return
						}
						if c >= 0x40 && c <= 0x7e {
							key = map[byte]string{'A': "up", 'B': "down", 'C': "right", 'D': "left"}[c]
							break
						}
					}
				}
			}
		}
		if key != "" {
			out <- key
		}
	}
}
