
extern fn Init() void;
pub fn init() !void {
    return Init();
}


pub const State = enum(u32) {
    INIT,
    LOADING,
    ACTIVE,
    SHUTDOWN,
    FAILING,
    FAILED,
};

pub const HostState = extern struct {
    // jmp_buf abortframe;

    // int state;
    state: State,

    // unsigned int framecount; ///< incremented every frame, never reset, >0 means Host_AbortCurrentFrame() is possible
    framecount: usize,

    // double realtime;         ///< the accumulated mainloop time since application started (with filtering), without any slowmo or clamping
    realtime: f64,

    // double dirtytime;        ///< the main loop wall time for this frame, equal to Sys_DirtyTime() at the start of this host frame
    dirtytime: f64,

    // double sleeptime;        ///< time spent sleeping after the last frame
    sleeptime: f64,

    // qbool restless;          ///< don't sleep
    restless: bool,

    // qbool paused;            ///< global paused state, pauses both client and server
    paused: bool,

    // cmd_buf_t *cbuf;
    cmd_buffer: *[]const u8,

    hook: Hook,
};

const Hook = struct {
    // void (*ConnectLocal)(void);
    ConnectLocal: *const fn() void,
    // void (*Disconnect)(qbool, const char *, ... );
    Disconnect: *const fn(i1:bool, i2:[]const u8) void,
    // void (*ToggleMenu)(void);
    ToggleMenu: *const fn() void,
    // void (*CL_SendCvar)(struct cmd_state_s *);
    // ConnectLocal: *const fn() void,
    // void (*SV_SendCvar)(struct cmd_state_s *);
    // ConnectLocal: *const fn() void,
    // void (*SV_Shutdown)(void);
    SV_Shutdown: *const fn() void,
};
