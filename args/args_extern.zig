const std = @import("std");

extern fn ArgsInit(init_juicy: *const std.process.Init) *ArgsState;
pub fn init(init_juicy: *const std.process.Init) *ArgsState {
    return ArgsInit(init_juicy);
}

extern fn ArgsGet() *ArgsState;
pub fn get() *ArgsState {
    return ArgsGet();
}

pub const ArgsState = struct {
    // --developer, --developer2, --developer3
    // 0 = Off, 1 = Dev Mode, 2 = Higher Verbosity Dev Mode
    developer_level: u8 = 0,

    io: std.Io,

    // --noterminal, --nostdout, --stderr
    output_io: ?std.Io.File = null,

    //Config/Game Directories
    // --customgamename
    // --customgamenetworkfiltername
    // --customgamedirname1
    // --customgamedirname2
    // --customgamescreenshotname
    // --customgameuserdirname
    // --basedir
    base_dir: ?[]const u8 = null,
    // --userdir
    // user_dir: ?[]const u8 = null,
    // --nohome
    // no_home: bool = false,
    // --home
    // home: ?[]const u8 = null,
    // --mygames
    // my_games: ?[]const u8 = null,
    // --savedgames
    // saved_games: ?[]const u8 = null,

    // --libav
    // libav: bool = false,
    // --demo
    // demo: ?[]const u8 = null,
    // --capturedemo
    // capture_demo: ?[]const u8 = null,
    // --benchmark
    // benchmark: bool = false,
    // --benchmarkruns
    // benchmark_runs: u32 = 0,
    // --benchmarkruns_skipfirst
    // benchmark_runs_skip_first: u32 = 0,
    // --listen
    // listen: bool = false,
    // --nocdaudio
    // no_cdaudio: bool = false,
    // --profilegameonly
    // profile_game_only: bool = false,
    // --noconsole
    // no_console: bool = false,
    // --nolibav
    // no_libav: bool = false,
    // --noconfig
    // no_config: bool = false,
    // --condebug
    // con_debug: bool = false,
    // --readonly
    // readonly: bool = false,
    // --noopt
    // no_opt: bool = false,
    // --noselfpack
    // no_selfpack: bool = false,
    // --sessionid
    // session_id: ?[]const u8 = null,
    // --dedicated
    // dedicated: bool = false,
    // --nocrashdialog
    // no_crash_dialog: bool = false,
    // --forceqmenu
    // force_qmenu: bool = false,
    // --useqmenu
    // use_qmenu: bool = false,
    // --port
    // port: u16 = 0,
    // --ip
    // ip: ?[]const u8 = null,
    // --ipport
    // ip_port: u16 = 0,
    // --udpport
    // udp_port: u16 = 0,
    // --texgamma
    // tex_gamma: f32 = 0.0,
    // --texcontrast
    // tex_contrast: f32 = 0.0,
    // --texbrightness
    // tex_brightness: f32 = 0.0,
    // --norunaway
    // no_runaway: bool = false,
    // --novorbis
    // no_vorbis: bool = false,
    // --sndquad
    // snd_quad: bool = false,
    // --sndstereo
    // snd_stereo: bool = false,
    // --sndmono
    // snd_mono: bool = false,
    // --sndspeed
    // snd_speed: u32 = 0,
    // --sndbits
    // snd_bits: u32 = 0,
    // --nosound
    // no_sound: bool = false,
    // --simsound
    // sim_sound: bool = false,
    // --noxmp
    // no_xmp: bool = false,
    // --nosse
    // no_sse: bool = false,
    // --nosse2
    // no_sse2: bool = false,
    // --forcesse
    // force_sse: bool = false,
    // --forcesse2
    // force_sse2: bool = false,
    // --nonice
    // no_nice: bool = false,
    // --gl_driver
    // gl_driver: ?[]const u8 = null,
    // --safe
    // safe: bool = false,
    // +vid_fullscreen
    // vid_fullscreen: bool = false,
    // --fullscreen
    // fullscreen: bool = false,
    // +vid_borderless
    // vid_borderless: bool = false,
    // --borderless
    // borderless: bool = false,
    // +vid_width
    // vid_width: u32 = 0,
    // --width
    // width: u32 = 0,
    // +vid_height
    // vid_height: u32 = 0,
    // --height
    // height: u32 = 0,
    // --density
    // density: f32 = 0.0,
    // --touchscreen_ydpi
    // touchscreen_ydpi: f32 = 0.0,
    // --touchscreen_xdpi
    // touchscreen_xdpi: f32 = 0.0,

    pub fn init(juicy_init: *const std.process.Init) !ArgsState {
        const gpa = juicy_init.gpa;
        var args_iter = try juicy_init.minimal.args.iterateAllocator(gpa);
        defer args_iter.deinit();

        var parser = ArgsState{
            .io = juicy_init.io,
            .output_io = std.Io.File.stdout(),
        };

        while (args_iter.next()) |a| {
            if (std.mem.eql(u8, a, "--developer")) {
                parser.developer_level = 1;
            }
            if (std.mem.eql(u8, a, "--developer2")) {
                parser.developer_level = 2;
            }
            if (std.mem.eql(u8, a, "--developer3")) {
                parser.developer_level = 3;
            }
            if (std.mem.eql(u8, a, "--noterminal") or std.mem.eql(u8, a, "--nostdout")) {
                parser.output_io = null;
            }
            if (std.mem.eql(u8, a, "--stderr")) {
                parser.output_io = std.Io.File.stderr();
            }
            // if (std.mem.eql(u8, a, "--basedir")) {
            //     if (args_iter.next()) |d| parser.base_dir = try alloc.dupe(u8, d);
            // }
            // if (std.mem.eql(u8, a, "--userdir")) {
            //     if (args_iter.next()) |d| parser.user_dir = try alloc.dupe(u8, d);
            // }
            // if (std.mem.eql(u8, a, "--home")) {
            //     if (args_iter.next()) |d| parser.home = try alloc.dupe(u8, d);
            // }
            // if (std.mem.eql(u8, a, "--mygames")) {
            //     if (args_iter.next()) |d| parser.my_games = try alloc.dupe(u8, d);
            // }
            // if (std.mem.eql(u8, a, "--savedgames")) {
            //     if (args_iter.next()) |d| parser.saved_games = try alloc.dupe(u8, d);
            // }
            // if (std.mem.eql(u8, a, "--nohome")) {
            //     parser.no_home = true;
            // }
            // if (std.mem.eql(u8, a, "--libav")) {
            //     parser.libav = true;
            // }
            // if (std.mem.eql(u8, a, "--demo")) {
            //     if (args_iter.next()) |d| parser.demo = try alloc.dupe(u8, d);
            // }
            // if (std.mem.eql(u8, a, "--capturedemo")) {
            //     if (args_iter.next()) |d| parser.capture_demo = try alloc.dupe(u8, d);
            // }
            // if (std.mem.eql(u8, a, "--benchmark")) {
            //     parser.benchmark = true;
            // }
            // if (std.mem.eql(u8, a, "--benchmarkruns")) {
            //     if (args_iter.next()) |v| parser.benchmark_runs = std.fmt.parseInt(u32, v, 10) catch 0;
            // }
            // if (std.mem.eql(u8, a, "--benchmarkruns_skipfirst")) {
            //     if (args_iter.next()) |v| parser.benchmark_runs_skip_first = std.fmt.parseInt(u32, v, 10) catch 0;
            // }
            // if (std.mem.eql(u8, a, "--listen")) {
            //     parser.listen = true;
            // }
            // if (std.mem.eql(u8, a, "--nocdaudio")) {
            //     parser.no_cdaudio = true;
            // }
            // if (std.mem.eql(u8, a, "--profilegameonly")) {
            //     parser.profile_game_only = true;
            // }
            // if (std.mem.eql(u8, a, "--noconsole")) {
            //     parser.no_console = true;
            // }
            // if (std.mem.eql(u8, a, "--nolibav")) {
            //     parser.no_libav = true;
            // }
            // if (std.mem.eql(u8, a, "--noconfig")) {
            //     parser.no_config = true;
            // }
            // if (std.mem.eql(u8, a, "--condebug")) {
            //     parser.con_debug = true;
            // }
            // if (std.mem.eql(u8, a, "--readonly")) {
            //     parser.readonly = true;
            // }
            // if (std.mem.eql(u8, a, "--noopt")) {
            //     parser.no_opt = true;
            // }
            // if (std.mem.eql(u8, a, "--noselfpack")) {
            //     parser.no_selfpack = true;
            // }
            // if (std.mem.eql(u8, a, "--sessionid")) {
            //     if (args_iter.next()) |d| parser.session_id = try alloc.dupe(u8, d);
            // }
            // if (std.mem.eql(u8, a, "--dedicated")) {
            //     parser.dedicated = true;
            // }
            // if (std.mem.eql(u8, a, "--nocrashdialog")) {
            //     parser.no_crash_dialog = true;
            // }
            // if (std.mem.eql(u8, a, "--forceqmenu")) {
            //     parser.force_qmenu = true;
            // }
            // if (std.mem.eql(u8, a, "--useqmenu")) {
            //     parser.use_qmenu = true;
            // }
            // if (std.mem.eql(u8, a, "--port")) {
            //     if (args_iter.next()) |v| parser.port = std.fmt.parseInt(u16, v, 10) catch 0;
            // }
            // if (std.mem.eql(u8, a, "--ip")) {
            //     if (args_iter.next()) |d| parser.ip = try alloc.dupe(u8, d);
            // }
            // if (std.mem.eql(u8, a, "--ipport")) {
            //     if (args_iter.next()) |v| parser.ip_port = std.fmt.parseInt(u16, v, 10) catch 0;
            // }
            // if (std.mem.eql(u8, a, "--udpport")) {
            //     if (args_iter.next()) |v| parser.udp_port = std.fmt.parseInt(u16, v, 10) catch 0;
            // }
            // if (std.mem.eql(u8, a, "--texgamma")) {
            //     if (args_iter.next()) |v| parser.tex_gamma = std.fmt.parseFloat(f32, v) catch 0.0;
            // }
            // if (std.mem.eql(u8, a, "--texcontrast")) {
            //     if (args_iter.next()) |v| parser.tex_contrast = std.fmt.parseFloat(f32, v) catch 0.0;
            // }
            // if (std.mem.eql(u8, a, "--texbrightness")) {
            //     if (args_iter.next()) |v| parser.tex_brightness = std.fmt.parseFloat(f32, v) catch 0.0;
            // }
            // if (std.mem.eql(u8, a, "--norunaway")) {
            //     parser.no_runaway = true;
            // }
            // if (std.mem.eql(u8, a, "--novorbis")) {
            //     parser.no_vorbis = true;
            // }
            // if (std.mem.eql(u8, a, "--sndquad")) {
            //     parser.snd_quad = true;
            // }
            // if (std.mem.eql(u8, a, "--sndstereo")) {
            //     parser.snd_stereo = true;
            // }
            // if (std.mem.eql(u8, a, "--sndmono")) {
            //     parser.snd_mono = true;
            // }
            // if (std.mem.eql(u8, a, "--sndspeed")) {
            //     if (args_iter.next()) |v| parser.snd_speed = std.fmt.parseInt(u32, v, 10) catch 0;
            // }
            // if (std.mem.eql(u8, a, "--sndbits")) {
            //     if (args_iter.next()) |v| parser.snd_bits = std.fmt.parseInt(u32, v, 10) catch 0;
            // }
            // if (std.mem.eql(u8, a, "--nosound")) {
            //     parser.no_sound = true;
            // }
            // if (std.mem.eql(u8, a, "--simsound")) {
            //     parser.sim_sound = true;
            // }
            // if (std.mem.eql(u8, a, "--noxmp")) {
            //     parser.no_xmp = true;
            // }
            // if (std.mem.eql(u8, a, "--nosse")) {
            //     parser.no_sse = true;
            // }
            // if (std.mem.eql(u8, a, "--nosse2")) {
            //     parser.no_sse2 = true;
            // }
            // if (std.mem.eql(u8, a, "--forcesse")) {
            //     parser.force_sse = true;
            // }
            // if (std.mem.eql(u8, a, "--forcesse2")) {
            //     parser.force_sse2 = true;
            // }
            // if (std.mem.eql(u8, a, "--nonice")) {
            //     parser.no_nice = true;
            // }
            // if (std.mem.eql(u8, a, "--gl_driver")) {
            //     if (args_iter.next()) |d| parser.gl_driver = try alloc.dupe(u8, d);
            // }
            // if (std.mem.eql(u8, a, "--safe")) {
            //     parser.safe = true;
            // }
            // if (std.mem.eql(u8, a, "--fullscreen")) {
            //     parser.fullscreen = true;
            // }
            // if (std.mem.eql(u8, a, "+vid_fullscreen")) {
            //     parser.vid_fullscreen = true;
            // }
            // if (std.mem.eql(u8, a, "--borderless")) {
            //     parser.borderless = true;
            // }
            // if (std.mem.eql(u8, a, "+vid_borderless")) {
            //     parser.vid_borderless = true;
            // }
            // if (std.mem.eql(u8, a, "--width")) {
            //     if (args_iter.next()) |v| parser.width = std.fmt.parseInt(u32, v, 10) catch 0;
            // }
            // if (std.mem.eql(u8, a, "+vid_width")) {
            //     if (args_iter.next()) |v| parser.vid_width = std.fmt.parseInt(u32, v, 10) catch 0;
            // }
            // if (std.mem.eql(u8, a, "--height")) {
            //     if (args_iter.next()) |v| parser.height = std.fmt.parseInt(u32, v, 10) catch 0;
            // }
            // if (std.mem.eql(u8, a, "+vid_height")) {
            //     if (args_iter.next()) |v| parser.vid_height = std.fmt.parseInt(u32, v, 10) catch 0;
            // }
            // if (std.mem.eql(u8, a, "--density")) {
            //     if (args_iter.next()) |v| parser.density = std.fmt.parseFloat(f32, v) catch 0.0;
            // }
            // if (std.mem.eql(u8, a, "--touchscreen_ydpi")) {
            //     if (args_iter.next()) |v| parser.touchscreen_ydpi = std.fmt.parseFloat(f32, v) catch 0.0;
            // }
            // if (std.mem.eql(u8, a, "--touchscreen_xdpi")) {
            //     if (args_iter.next()) |v| parser.touchscreen_xdpi = std.fmt.parseFloat(f32, v) catch 0.0;
            // }
        }

        return parser;
    }
};

