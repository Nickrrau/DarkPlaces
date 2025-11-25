const std = @import("std");
const ArgsState = @import("args_extern.zig").ArgsState;

pub var global_state: ?ArgsState = null;

pub export fn ArgsInit(alloc: *const std.mem.Allocator) *ArgsState {
    std.debug.assert(global_state == null);
    global_state = ArgsState.init(alloc.*) catch @panic("Failed to init arg state");
    return &global_state.?;
}

pub export fn ArgsGet() *ArgsState {
    std.debug.assert(global_state != null);
    return &global_state.?;
}
