const std = @import("std");
const builtin = @import("builtin");

pub const SpinLock = std.atomic.Value(u32);
pub const Atomic = std.atomic.Value(u32);

pub const Mutex = std.Thread.Mutex.Recursive;
pub const Cond = std.Thread.Condition;
pub const Thread = std.Thread;
pub const Barrier = struct {
    needed: isize,
    called: isize,
    mutex: Mutex,
    cond: Cond,
};

const ThreadData = struct {
    fn_ptr: *const fn (data: ?*anyopaque) callconv(.C) isize,
    data: ?*anyopaque,
};

fn threadWrapper(data: ?*anyopaque) callconv(.C) void {
    if (data) |d| {
        const thread_data: *ThreadData = @ptrCast(@alignCast(d));
        _ = thread_data.fn_ptr(thread_data.data);
        std.heap.c_allocator.destroy(thread_data);
    }
}

// Zig Internal API

pub fn zig_createMutex() !?*Mutex {
    const mutex = try std.heap.c_allocator.create(Mutex);
    mutex.* = Mutex.init;
    return mutex;
}

pub fn zig_destroyMutex(mutex: ?*Mutex) void {
    if (mutex) |m| {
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
        if (m.lock_count == 0) return 0;
        m.unlock();
        return 0;
    }
    return -1;
}

pub fn zig_createCond() !?*Cond {
    const cond = try std.heap.c_allocator.create(Cond);
    cond.* = Cond{};
    return cond;
}

pub fn zig_destroyCond(cond: ?*Cond) void {
    if (cond) |c| {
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
            c.wait(&m.mutex);
            return 0;
        }
    }
    return -1;
}

pub fn zig_createThread(fn_ptr: *const fn (data: ?*anyopaque) callconv(.C) isize, data: ?*anyopaque) !?*Thread {
    const thread_data = try std.heap.c_allocator.create(ThreadData);
    thread_data.fn_ptr = fn_ptr;
    thread_data.data = data;

    const thread = try std.heap.c_allocator.create(Thread);
    thread.* = std.Thread.spawn(.{}, threadWrapper, .{thread_data}) catch {
        std.heap.c_allocator.destroy(thread_data);
        std.heap.c_allocator.destroy(thread);
        return error.ThreadSpawnFailed;
    };

    return thread;
}

pub fn zig_waitThread(thread: ?*Thread, retval: isize) isize {
    _ = retval;
    if (thread) |t| {
        t.join();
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
        .mutex = Mutex.init,
        .cond = Cond{},
    };
    return barrier;
}

pub fn zig_destroyBarrier(barrier: ?*Barrier) void {
    if (barrier) |b| {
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
                b.cond.wait(&b.mutex.mutex);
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

export fn _Thread_CreateThread(fn_ptr: *const fn (data: ?*anyopaque) callconv(.C) c_int, data: ?*anyopaque, filename: [*c]const u8, fileline: c_int) ?*anyopaque {
    const zig_fn: *const fn (data: ?*anyopaque) callconv(.C) isize = @ptrCast(fn_ptr);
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
