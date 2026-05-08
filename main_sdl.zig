const std = @import("std");
const zvar = @import("zvar");
const args = @import("args/args_extern.zig");
const sys_ext = @import("sys_extern.zig");
const host_ext = @import("host_extern.zig");
const c = @import("c");

pub const qbool = bool;

extern var sys: sys_ext.SysState;
extern var host: host_ext.HostState;

export const sys_supportsdlgetticks: bool = true;
export var nocrashdialog: bool = true;

pub extern "ntdll" fn NtQueryTimerResolution(
    MaximumTime: *std.os.windows.ULONG,
    MinimumTime: *std.os.windows.ULONG,
    CurrentTime: *std.os.windows.ULONG,
) callconv(.winapi) std.os.windows.NTSTATUS;

pub extern "ntdll" fn NtSetTimerResolution(
    DesiredTime: std.os.windows.ULONG,
    SetResolution: std.os.windows.BOOL,
    ActualTime: *std.os.windows.ULONG,
) callconv(.winapi) std.os.windows.NTSTATUS;

pub export var zig: zvar.cvar_t = .{
    .flags = c.CF_SHARED,
    .name = "zig",
    .string = "0",
    .description = "Test CVAR from Zig",
};

pub export fn testZig() void {
    const t: [*c]c.cvar_s = @ptrCast(&zig);
    c.Cvar_RegisterVariable(t);
}

pub export fn Zig_RegisterVariable(variable: [*c]zvar.cvar_t) callconv(.c) void {
    zvar.global_registry.register(variable);
}

pub fn main(init: std.process.Init) !void {
    std.debug.print("Entered Main\n", .{});
    const gpa = init.gpa;

    const argv: []const [:0]const u8 = try init.minimal.args.toSlice(gpa);
    sys.argc = @intCast(argv.len);
    sys.argv = @ptrCast(@constCast(argv.ptr));

    // Initialize args BEFORE calling Sys_Main since C code needs it
    const parsed_args = args.init(&init);
    _ = parsed_args;

    var cvar_arena = std.heap.ArenaAllocator.init(gpa);
    defer cvar_arena.deinit();

    var registry = zvar.CVARRegistry(zvar.cvar_t).init(cvar_arena.allocator());
    defer registry.deinit(cvar_arena.allocator());
    zvar.global_registry = &registry;

    // timer resolution
    setTimeResolution();

    Sys_SDL_Init();

    c.Host_Init();
    // try host.init();

    while (true) c.Sys_Frame();

    std.debug.print("{d}\n", .{registry.registry.get("zig").?.integer});
}

fn frame() void {
    var time: f64 = 0;
    var new_time: f64 = 0;
    var sleep_time: f64 = 0;

    if (host.state >= .SHUTDOWN) {
        c.Host_Shutdown();
        return;
    }

    new_time = c.Sys_DirtyTime();
    time = c.Sys_UpdateTime(new_time, host.dirtytime);
    host.realtime += time;
    host.dirtytime = new_time;

    sleep_time = c.Host_Frame(time);
    sleep_time -= c.Sys_DirtyTime() - host.dirtytime;

    host.sleep_time = c.Sys_Sleep(sleep_time);
}

fn setTimeResolution() void {
    _ = c.timeBeginPeriod(1);
    var worst_res: u32 = 0;
    var best_res: u32 = 0;
    var cur_res: u32 = 0;
    _ = NtQueryTimerResolution(&worst_res, &best_res, &cur_res);
    if (cur_res > best_res) {
        _ = NtSetTimerResolution(best_res, .TRUE, &cur_res);
    }
    _ = std.os.windows.ntdll.RtlQueryPerformanceCounter(
        @ptrCast(&c.PerformanceFreq),
        // null,
    );
}

pub export fn Sys_SDL_Delay(ms: c_uint) void {
    c.SDL_Delay(ms);
}

pub export fn Sys_SDL_GetTicks() c_uint {
    return c.SDL_GetTicks();
}

pub export fn Sys_SDL_Init() void {
    if (c.SDL_Init(0) < 0) {
        c.Sys_Error("SDL_Init failed: %s\n", c.SDL_GetError());
    }

    if (!(c.Sys_CheckParm("-nocrashdialog") == 0)) {
        nocrashdialog = false;
    }
}

pub export fn Sys_SDL_Shutdown() void {
    c.SDL_Quit();
}

pub export fn Sys_SDL_Dialog(title: [*c]const u8, string: [*c]const u8) void {
    if (!nocrashdialog) {
        _ = c.SDL_ShowSimpleMessageBox(c.SDL_MESSAGEBOX_ERROR, title, string, null);
    }
}
