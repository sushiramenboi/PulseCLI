package host

import (
	"net"
	"path/filepath"
	"syscall"
	"unsafe"
)

var (
	kernel         = syscall.NewLazyDLL("kernel32.dll")
	times          = kernel.NewProc("GetSystemTimes")
	memory         = kernel.NewProc("GlobalMemoryStatusEx")
	space          = kernel.NewProc("GetDiskFreeSpaceExW")
	uptime         = kernel.NewProc("GetTickCount64")
	systemDir      = windowsSystemDir()
	interfaceStats = interfaceProc()
)

func windowsSystemDir() string {
	var buf [32768]uint16
	n, _, _ := kernel.NewProc("GetSystemDirectoryW").Call(uintptr(unsafe.Pointer(&buf[0])), uintptr(len(buf)))
	if n == 0 || n >= uintptr(len(buf)) {
		return ""
	}
	return syscall.UTF16ToString(buf[:n])
}

func interfaceProc() *syscall.LazyProc {
	if systemDir == "" {
		return nil
	}
	p := syscall.NewLazyDLL(filepath.Join(systemDir, "iphlpapi.dll")).NewProc("GetIfEntry2")
	if p.Find() != nil {
		return nil
	}
	return p
}

// MIB_IF_ROW2 from netioapi.h. Request one adapter at a time by index
// rather than retaining pointers into an OS-allocated interface table.
type adapterStats struct {
	luid                                                  uint64
	index                                                 uint32
	guid                                                  [16]byte
	alias, description                                    [257]uint16
	addrLen                                               uint32
	addr, permanentAddr                                   [32]byte
	mtu, kind, tunnel, media, physical, access, direction uint32
	flags                                                 byte
	operation, admin, connected                           uint32
	network                                               [16]byte
	connection                                            uint32
	txSpeed, rxSpeed                                      uint64
	inbound                                               uint64
	inputStats                                            [8]uint64
	outbound                                              uint64
	outputStats                                           [8]uint64
}

// Both supported Windows architectures use this 64-bit layout.
var _ [1352]byte = [unsafe.Sizeof(adapterStats{})]byte{}
var _ [1208]byte = [unsafe.Offsetof(adapterStats{}.inbound)]byte{}

func windowsNetwork(r *raw) {
	if interfaceStats == nil {
		return
	}
	list, err := net.Interfaces()
	if err != nil {
		return
	}
	for _, iface := range list {
		if iface.Flags&net.FlagUp == 0 || iface.Flags&net.FlagLoopback != 0 {
			continue
		}
		row := adapterStats{index: uint32(iface.Index)}
		code, _, _ := interfaceStats.Call(uintptr(unsafe.Pointer(&row)))
		if code != 0 || row.operation != 1 || row.kind == 131 {
			continue
		} // skip tunnels
		r.netOK = true
		r.rx += row.inbound
		r.tx += row.outbound
	}
}

func counters() raw {
	var r raw
	var idle, kernelTicks, userTicks uint64
	if ok, _, _ := times.Call(uintptr(unsafe.Pointer(&idle)), uintptr(unsafe.Pointer(&kernelTicks)), uintptr(unsafe.Pointer(&userTicks))); ok != 0 {
		r.total = kernelTicks + userTicks // The kernel count already includes idle ticks.
		r.busy = r.total - min(idle, r.total)
	}
	var mem struct {
		size, load          uint32
		physical, available uint64
		rest                [5]uint64
	}
	mem.size = uint32(unsafe.Sizeof(mem))
	if ok, _, _ := memory.Call(uintptr(unsafe.Pointer(&mem))); ok != 0 {
		r.host.MemoryTotal = mem.physical
		r.host.MemoryUsed = mem.physical - min(mem.available, mem.physical)
	}
	if volume := filepath.VolumeName(systemDir); volume != "" {
		root, _ := syscall.UTF16PtrFromString(volume + "\\")
		var free, total uint64
		if ok, _, _ := space.Call(uintptr(unsafe.Pointer(root)), uintptr(unsafe.Pointer(&free)), uintptr(unsafe.Pointer(&total)), 0); ok != 0 {
			r.host.DiskTotal = total
			r.host.DiskUsed = total - min(total, free)
		}
	}
	ms, _, _ := uptime.Call()
	r.host.Uptime = int64(ms / 1000)
	windowsNetwork(&r)
	return r
}
