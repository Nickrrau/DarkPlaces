const std = @import("std");
const builtin = @import("builtin");
const windows = std.os.windows;

pub const SpinLock = std.atomic.Value(u32);
pub const Atomic = std.atomic.Value(u32);

const is_windows = builtin.os.tag == .windows;

const INFINITE: windows.DWORD = 0xffffffff;

extern "kernel32" fn CreateThread(
    lpThreadAttributes: ?*anyopaque,
    dwStackSize: usize,
    lpStartAddress: *const fn (windows.LPVOID) callconv(.winapi) windows.DWORD,
    lpParameter: ?windows.LPVOID,
    dwCreationFlags: windows.DWORD,
    lpThreadId: ?*windows.DWORD,
) callconv(.winapi) ?windows.HANDLE;
extern "kernel32" fn WaitForSingleObject(hHandle: windows.HANDLE, dwMilliseconds: windows.DWORD) callconv(.winapi) windows.DWORD;
extern "kernel32" fn SleepConditionVariableCS(
    ConditionVariable: *windows.CONDITION_VARIABLE,
    CriticalSection: *windows.CRITICAL_SECTION,
    dwMilliseconds: windows.DWORD,
) callconv(.winapi) windows.BOOL;
extern "kernel32" fn TryEnterCriticalSection(lpCriticalSection: *windows.CRITICAL_SECTION) callconv(.winapi) windows.BOOL;

extern "c" fn pthread_mutex_init(mutex: *std.c.pthread_mutex_t, attr: ?*const anyopaque) std.c.E;
extern "c" fn pthread_cond_init(cond: *std.c.pthread_cond_t, attr: ?*const anyopaque) std.c.E;

pub const Mutex = if (is_windows) struct {
    cs: windows.CRITICAL_SECTION = undefined,

    pub fn init() Mutex {
        var mutex: Mutex = undefined;
        _ = windows.ntdll.RtlInitializeCriticalSection(&mutex.cs);
        return mutex;
    }

    pub fn deinit(mutex: *Mutex) void {
        _ = windows.ntdll.RtlDeleteCriticalSection(&mutex.cs);
    }

    pub fn lock(mutex: *Mutex) void {
        _ = windows.ntdll.RtlEnterCriticalSection(&mutex.cs);
    }

    pub fn unlock(mutex: *Mutex) void {
        _ = windows.ntdll.RtlLeaveCriticalSection(&mutex.cs);
    }

    pub fn tryLock(mutex: *Mutex) bool {
        return TryEnterCriticalSection(&mutex.cs) != windows.FALSE;
    }
} else struct {
    mutex: std.c.pthread_mutex_t = std.c.PTHREAD_MUTEX_INITIALIZER,
    owner: ?std.c.pthread_t = null,
    lock_count: usize = 0,

    pub fn init() Mutex {
        var mutex: Mutex = .{};
        _ = pthread_mutex_init(&mutex.mutex, null);
        return mutex;
    }

    pub fn deinit(mutex: *Mutex) void {
        _ = std.c.pthread_mutex_destroy(&mutex.mutex);
    }

    pub fn lock(mutex: *Mutex) void {
        const self = std.c.pthread_self();
        if (mutex.owner) |owner| {
            if (owner == self) {
                mutex.lock_count += 1;
                return;
            }
        }

        _ = std.c.pthread_mutex_lock(&mutex.mutex);
        mutex.owner = self;
        mutex.lock_count = 1;
    }

    pub fn unlock(mutex: *Mutex) void {
        if (mutex.lock_count == 0) return;
        mutex.lock_count -= 1;
        if (mutex.lock_count == 0) {
            mutex.owner = null;
            _ = std.c.pthread_mutex_unlock(&mutex.mutex);
        }
    }

    pub fn tryLock(mutex: *Mutex) bool {
        const self = std.c.pthread_self();
        if (mutex.owner) |owner| {
            if (owner == self) {
                mutex.lock_count += 1;
                return true;
            }
        }

        if (std.c.pthread_mutex_trylock(&mutex.mutex) != .SUCCESS) return false;
        mutex.owner = self;
        mutex.lock_count = 1;
        return true;
    }
};

pub const Cond = if (is_windows) struct {
    cond: windows.CONDITION_VARIABLE = windows.CONDITION_VARIABLE_INIT,

    pub fn init() Cond {
        return .{};
    }

    pub fn deinit(cond: *Cond) void {
        _ = cond;
    }

    pub fn signal(cond: *Cond) void {
        windows.ntdll.RtlWakeConditionVariable(&cond.cond);
    }

    pub fn broadcast(cond: *Cond) void {
        windows.ntdll.RtlWakeAllConditionVariable(&cond.cond);
    }

    pub fn wait(cond: *Cond, mutex: *Mutex) void {
        _ = SleepConditionVariableCS(&cond.cond, &mutex.cs, INFINITE);
    }
} else struct {
    cond: std.c.pthread_cond_t = std.c.PTHREAD_COND_INITIALIZER,

    pub fn init() Cond {
        var cond: Cond = .{};
        _ = pthread_cond_init(&cond.cond, null);
        return cond;
    }

    pub fn deinit(cond: *Cond) void {
        _ = std.c.pthread_cond_destroy(&cond.cond);
    }

    pub fn signal(cond: *Cond) void {
        _ = std.c.pthread_cond_signal(&cond.cond);
    }

    pub fn broadcast(cond: *Cond) void {
        _ = std.c.pthread_cond_broadcast(&cond.cond);
    }

    pub fn wait(cond: *Cond, mutex: *Mutex) void {
        const saved_count = mutex.lock_count;
        mutex.owner = null;
        mutex.lock_count = 0;
        _ = std.c.pthread_cond_wait(&cond.cond, &mutex.mutex);
        mutex.owner = std.c.pthread_self();
        mutex.lock_count = saved_count;
    }
};

pub const Thread = if (is_windows) struct {
    handle: windows.HANDLE,
} else struct {
    handle: std.c.pthread_t,
};
pub const Barrier = struct {
    needed: isize,
    called: isize,
    mutex: Mutex,
    cond: Cond,
};

const ThreadData = struct {
    fn_ptr: *const fn (data: ?*anyopaque) callconv(.c) isize,
    data: ?*anyopaque,
};

fn posixThreadWrapper(data: ?*anyopaque) callconv(.c) ?*anyopaque {
    if (data) |d| {
        const thread_data: *ThreadData = @ptrCast(@alignCast(d));
        _ = thread_data.fn_ptr(thread_data.data);
        std.heap.c_allocator.destroy(thread_data);
    }
    return null;
}

fn windowsThreadWrapper(data: windows.LPVOID) callconv(.winapi) windows.DWORD {
    const thread_data: *ThreadData = @ptrCast(@alignCast(data));
    _ = thread_data.fn_ptr(thread_data.data);
    std.heap.c_allocator.destroy(thread_data);
    return 0;
}

// Zig Internal API

pub fn zig_createMutex() !?*Mutex {
    const mutex = try std.heap.c_allocator.create(Mutex);
    mutex.* = Mutex.init();
    return mutex;
}

pub fn zig_destroyMutex(mutex: ?*Mutex) void {
    if (mutex) |m| {
        m.deinit();
        std.heap.c_allocator.destroy(m);
    }
}

pub fn zig_lockMutex(mutex: ?*Mutex) isize {
    if (mutex) |m| {
        m.lock();
        return 0;
    }
    return -1;
}

pub fn zig_unlockMutex(mutex: ?*Mutex) isize {
    if (mutex) |m| {
        m.unlock();
        return 0;
    }
    return -1;
}

pub fn zig_createCond() !?*Cond {
    const cond = try std.heap.c_allocator.create(Cond);
    cond.* = Cond.init();
    return cond;
}

pub fn zig_destroyCond(cond: ?*Cond) void {
    if (cond) |c| {
        c.deinit();
        std.heap.c_allocator.destroy(c);
    }
}

pub fn zig_condSignal(cond: ?*Cond) isize {
    if (cond) |c| {
        c.signal();
        return 0;
    }
    return -1;
}

pub fn zig_condBroadcast(cond: ?*Cond) isize {
    if (cond) |c| {
        c.broadcast();
        return 0;
    }
    return -1;
}

pub fn zig_condWait(cond: ?*Cond, mutex: ?*Mutex) isize {
    if (cond) |c| {
        if (mutex) |m| {
            c.wait(m);
            return 0;
        }
    }
    return -1;
}

pub fn zig_createThread(fn_ptr: *const fn (data: ?*anyopaque) callconv(.c) isize, data: ?*anyopaque) !?*Thread {
    const thread_data = try std.heap.c_allocator.create(ThreadData);
    thread_data.fn_ptr = fn_ptr;
    thread_data.data = data;

    const thread = try std.heap.c_allocator.create(Thread);
    if (is_windows) {
        const handle = CreateThread(null, 0, windowsThreadWrapper, thread_data, 0, null) orelse {
            std.heap.c_allocator.destroy(thread_data);
            std.heap.c_allocator.destroy(thread);
            return error.ThreadSpawnFailed;
        };
        thread.* = .{ .handle = handle };
    } else {
        var handle: std.c.pthread_t = undefined;
        if (std.c.pthread_create(&handle, null, posixThreadWrapper, thread_data) != .SUCCESS) {
            std.heap.c_allocator.destroy(thread_data);
            std.heap.c_allocator.destroy(thread);
            return error.ThreadSpawnFailed;
        }
        thread.* = .{ .handle = handle };
    }

    return thread;
}

pub fn zig_waitThread(thread: ?*Thread, retval: isize) isize {
    _ = retval;
    if (thread) |t| {
        if (is_windows) {
            _ = WaitForSingleObject(t.handle, INFINITE);
            windows.CloseHandle(t.handle);
        } else {
            _ = std.c.pthread_join(t.handle, null);
        }
        std.heap.c_allocator.destroy(t);
        return 0;
    }
    return -1;
}

pub fn zig_createBarrier(count: isize) !?*Barrier {
    const barrier = try std.heap.c_allocator.create(Barrier);
    barrier.* = Barrier{
        .needed = count,
        .called = 0,
        .mutex = Mutex.init(),
        .cond = Cond.init(),
    };
    return barrier;
}

pub fn zig_destroyBarrier(barrier: ?*Barrier) void {
    if (barrier) |b| {
        b.cond.deinit();
        b.mutex.deinit();
        std.heap.c_allocator.destroy(b);
    }
}

pub fn zig_waitBarrier(barrier: ?*Barrier) void {
    if (barrier) |b| {
        b.mutex.lock();
        defer b.mutex.unlock();

        b.called += 1;
        if (b.called == b.needed) {
            b.called = 0;
            b.cond.broadcast();
        } else {
            while (b.called > 0) {
                b.cond.wait(&b.mutex);
            }
        }
    }
}

pub fn zig_atomicGet(ref_: *const Atomic) isize {
    return @intCast(ref_.load(.acquire));
}

pub fn zig_atomicSet(ref_: *Atomic, v: isize) isize {
    ref_.store(@intCast(v), .release);
    return v;
}

pub fn zig_atomicAdd(ref_: *Atomic, v: isize) isize {
    return @intCast(ref_.fetchAdd(@intCast(v), .monotonic));
}

pub fn zig_atomicIncRef(ref_: *Atomic) void {
    _ = ref_.fetchAdd(1, .monotonic);
}

pub fn zig_atomicDecRef(ref_: *Atomic) bool {
    return ref_.fetchSub(1, .monotonic) == 1;
}

pub fn zig_atomicTryLock(lock: *SpinLock) bool {
    return lock.cmpxchgStrong(0, 1, .acquire, .monotonic) == null;
}

pub fn zig_atomicLock(lock: *SpinLock) !void {
    while (!zig_atomicTryLock(lock)) {
        try std.Thread.yield();
    }
}

pub fn zig_atomicUnlock(lock: *SpinLock) void {
    lock.store(0, .release);
}

pub fn zig_init() isize {
    return 0;
}

pub fn zig_shutdown() void {}

pub fn zig_hasThreads() bool {
    return true;
}

// C Public API

export fn Thread_Init() c_int {
    return @intCast(zig_init());
}

export fn Thread_Shutdown() void {
    zig_shutdown();
}

export fn Thread_HasThreads() bool {
    return zig_hasThreads();
}

export fn _Thread_CreateMutex(filename: [*c]const u8, fileline: c_int) ?*anyopaque {
    const mut: ?*anyopaque = @ptrCast(zig_createMutex() catch |err| {
        std.debug.panic("Failed to create mutex: {}", .{err});
    });
    if (builtin.mode == .Debug) {
        std.debug.print("{*} mutex create {s}:{d}\n", .{ mut, filename, fileline });
    }
    return mut;
}

export fn _Thread_DestroyMutex(mutex: ?*anyopaque, filename: [*c]const u8, fileline: c_int) void {
    if (builtin.mode == .Debug) {
        std.debug.print("{*} mutex destroy {s}:{d}\n", .{ mutex, filename, fileline });
    }
    if (mutex) |m| {
        zig_destroyMutex(@ptrCast(@alignCast(m)));
    }
}

export fn _Thread_LockMutex(mutex: ?*anyopaque, filename: [*c]const u8, fileline: c_int) c_int {
    if (builtin.mode == .Debug) {
        std.debug.print("{*} mutex lock {s}:{d}\n", .{ mutex, filename, fileline });
    }
    return @intCast(zig_lockMutex(if (mutex) |m| @ptrCast(@alignCast(m)) else null));
}

export fn _Thread_UnlockMutex(mutex: ?*anyopaque, filename: [*c]const u8, fileline: c_int) c_int {
    if (builtin.mode == .Debug) {
        std.debug.print("{*} mutex unlock {s}:{d}\n", .{ mutex, filename, fileline });
    }
    return @intCast(zig_unlockMutex(if (mutex) |m| @ptrCast(@alignCast(m)) else null));
}

export fn _Thread_CreateCond(filename: [*c]const u8, fileline: c_int) ?*anyopaque {
    const cond: ?*anyopaque = @ptrCast(zig_createCond() catch |err| {
        std.debug.panic("Failed to create condition: {}", .{err});
    });
    if (builtin.mode == .Debug) {
        std.debug.print("{*} cond create {s}:{d}\n", .{ cond, filename, fileline });
    }
    return cond;
}

export fn _Thread_DestroyCond(cond: ?*anyopaque, filename: [*c]const u8, fileline: c_int) void {
    if (builtin.mode == .Debug) {
        std.debug.print("{*} cond destroy {s}:{d}\n", .{ cond, filename, fileline });
    }
    if (cond) |c| {
        zig_destroyCond(@ptrCast(@alignCast(c)));
    }
}

export fn _Thread_CondSignal(cond: ?*anyopaque, filename: [*c]const u8, fileline: c_int) c_int {
    if (builtin.mode == .Debug) {
        std.debug.print("{*} cond signal {s}:{d}\n", .{ cond, filename, fileline });
    }
    return @intCast(zig_condSignal(if (cond) |c| @ptrCast(@alignCast(c)) else null));
}

export fn _Thread_CondBroadcast(cond: ?*anyopaque, filename: [*c]const u8, fileline: c_int) c_int {
    if (builtin.mode == .Debug) {
        std.debug.print("{*} cond broadcast {s}:{d}\n", .{ cond, filename, fileline });
    }
    return @intCast(zig_condBroadcast(if (cond) |c| @ptrCast(@alignCast(c)) else null));
}

export fn _Thread_CondWait(cond: ?*anyopaque, mutex: ?*anyopaque, filename: [*c]const u8, fileline: c_int) c_int {
    if (builtin.mode == .Debug) {
        std.debug.print("{*} cond wait {s}:{d}\n", .{ cond, filename, fileline });
    }
    return @intCast(zig_condWait(
        if (cond) |c| @ptrCast(@alignCast(c)) else null,
        if (mutex) |m| @ptrCast(@alignCast(m)) else null,
    ));
}

export fn _Thread_CreateThread(fn_ptr: *const fn (data: ?*anyopaque) callconv(.c) c_int, data: ?*anyopaque, filename: [*c]const u8, fileline: c_int) ?*anyopaque {
    const zig_fn: *const fn (data: ?*anyopaque) callconv(.c) isize = @ptrCast(fn_ptr);
    const thread: ?*anyopaque = @ptrCast(zig_createThread(zig_fn, data) catch |err| {
        std.debug.panic("Failed to create thread: {}", .{err});
    });
    if (builtin.mode == .Debug) {
        std.debug.print("{*} thread create {s}:{d}\n", .{ thread, filename, fileline });
    }
    return thread;
}

export fn _Thread_WaitThread(thread: ?*anyopaque, retval: c_int, filename: [*c]const u8, fileline: c_int) c_int {
    if (builtin.mode == .Debug) {
        std.debug.print("{*} thread wait {s}:{d}\n", .{ thread, filename, fileline });
    }
    return @intCast(zig_waitThread(if (thread) |t| @ptrCast(@alignCast(t)) else null, @intCast(retval)));
}

export fn _Thread_CreateBarrier(count: c_uint, filename: [*c]const u8, fileline: c_int) ?*anyopaque {
    const barrier: ?*anyopaque = @ptrCast(zig_createBarrier(@intCast(count)) catch |err| {
        std.debug.panic("Failed to create barrier: {}", .{err});
    });
    if (builtin.mode == .Debug) {
        std.debug.print("{*} barrier create({d}) {s}:{d}\n", .{ barrier, count, filename, fileline });
    }
    return barrier;
}

export fn _Thread_DestroyBarrier(barrier: ?*anyopaque, filename: [*c]const u8, fileline: c_int) void {
    if (builtin.mode == .Debug) {
        std.debug.print("{*} barrier destroy {s}:{d}\n", .{ barrier, filename, fileline });
    }
    if (barrier) |b| {
        zig_destroyBarrier(@ptrCast(@alignCast(b)));
    }
}

export fn _Thread_WaitBarrier(barrier: ?*anyopaque, filename: [*c]const u8, fileline: c_int) void {
    if (builtin.mode == .Debug) {
        std.debug.print("{*} barrier wait {s}:{d}\n", .{ barrier, filename, fileline });
    }
    if (barrier) |b| {
        zig_waitBarrier(@ptrCast(@alignCast(b)));
    }
}

export fn _Thread_AtomicGet(ref_: *Atomic, filename: [*c]const u8, fileline: c_int) c_int {
    if (builtin.mode == .Debug) {
        std.debug.print("{*} atomic get at {s}:{d}\n", .{ ref_, filename, fileline });
    }
    return @intCast(zig_atomicGet(ref_));
}

export fn _Thread_AtomicSet(ref_: *Atomic, v: c_int, filename: [*c]const u8, fileline: c_int) c_int {
    if (builtin.mode == .Debug) {
        std.debug.print("{*} atomic set {d} at {s}:{d}\n", .{ ref_, v, filename, fileline });
    }
    return @intCast(zig_atomicSet(ref_, @intCast(v)));
}

export fn _Thread_AtomicAdd(ref_: *Atomic, v: c_int, filename: [*c]const u8, fileline: c_int) c_int {
    if (builtin.mode == .Debug) {
        std.debug.print("{*} atomic add {d} at {s}:{d}\n", .{ ref_, v, filename, fileline });
    }
    return @intCast(zig_atomicAdd(ref_, @intCast(v)));
}

export fn _Thread_AtomicIncRef(ref_: *Atomic, filename: [*c]const u8, fileline: c_int) void {
    if (builtin.mode == .Debug) {
        std.debug.print("{*} atomic incref {s}:{d}\n", .{ ref_, filename, fileline });
    }
    zig_atomicIncRef(ref_);
}

export fn _Thread_AtomicDecRef(ref_: *Atomic, filename: [*c]const u8, fileline: c_int) bool {
    if (builtin.mode == .Debug) {
        std.debug.print("{*} atomic decref {s}:{d}\n", .{ ref_, filename, fileline });
    }
    return zig_atomicDecRef(ref_);
}

export fn _Thread_AtomicTryLock(lock: *SpinLock, filename: [*c]const u8, fileline: c_int) bool {
    if (builtin.mode == .Debug) {
        std.debug.print("{*} atomic try lock {s}:{d}\n", .{ lock, filename, fileline });
    }
    return zig_atomicTryLock(lock);
}

export fn _Thread_AtomicLock(lock: *SpinLock, filename: [*c]const u8, fileline: c_int) void {
    if (builtin.mode == .Debug) {
        std.debug.print("{*} atomic lock {s}:{d}\n", .{ lock, filename, fileline });
    }
    zig_atomicLock(lock) catch |err| {
        std.debug.panic("Failed to lock atomic: {}", .{err});
    };
}

export fn _Thread_AtomicUnlock(lock: *SpinLock, filename: [*c]const u8, fileline: c_int) void {
    if (builtin.mode == .Debug) {
        std.debug.print("{*} atomic unlock {s}:{d}\n", .{ lock, filename, fileline });
    }
    zig_atomicUnlock(lock);
}
