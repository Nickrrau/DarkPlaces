const std = @import("std");
const HostState = @import("host_extern.zig");
const c = @cImport({
    @cInclude("darkplaces.h");
    @cInclude("libcurl.h");
    @cInclude("utf8lib.h");
    @cInclude("taskqueue.h");
    @cInclude("quakedef.h");
});

extern fn Sys_SDL_Init() void;

pub var host: HostState = .{};

pub export fn Init() void {
    // Init SDL
    Sys_SDL_Init();

    // Init Memory
    c.Memory_Init();

    // clear hook state

    // init state
    // host.realtime = 0;

    // check params
    // update version
    // Sets the version string
    c.Host_UpdateVersion();

    // init cmd
    c.Cmd_Init();

    // init memory init commands
    c.Memory_Init_Commands();

    // init con
    c.Con_Init();

    // init u8
    c.u8_Init();

    // init curl commands
    c.Curl_Init_Commands();

    // init sys commands
    c.Sys_Init_Commands();

    // init com commands
    c.COM_Init_Commands();

    // init fs
    c.FS_Init();

    // init ProcessNice
    c.Sys_InitProcessNice();

    // init mathlib
    c.Mathlib_Init();

    // init session
    // c.Host_InitSession();

    // init crypto
    // init crypto commands
    c.Crypto_Init();
    c.Crypto_Init_Commands();

    // init net conn
    // init curl
    // init prvm
    // init mod
    // init world
    // init sv
    // init local
    c.NetConn_Init();
    c.Curl_Init();
    c.PRVM_Init();
    c.Mod_Init();
    c.World_Init();
    c.SV_Init();
    // c.Host_InitLocal();

    // init thread
    // init task queue
    _ = c.Thread_Init();
    c.TaskQueue_Init();

    // init cl
    c.CL_Init();

    // save inital state
    c.Cmd_SaveInitState();

    // add config text
    // execute add config text?
    // c.Host_AddConfigText(cmd_local);
    // c.Cbuf_Execute(cmd_local.cbuf); // cannot be in Host_AddConfigText as that would cause Host_LoadConfig_f to loop!

    // start video
    // start logging
    c.CL_StartVideo();
    c.Log_Start();

    // if not dedicated loading image, startup
    // check params
}

pub fn Shutdown() void {

}
