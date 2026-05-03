const std = @import("std");

var base_dir: ?[]const u8 = undefined;
var game: ?[]const u8 = undefined;
var custom_name: ?[]const u8 = undefined;

pub fn build(b: *std.Build) !void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    base_dir = b.option([]const u8, "basedir", "Location of local base game directory");
    game = b.option([]const u8, "game", "Game to run for");
    custom_name = b.option([]const u8, "custom_name", "Custom Name for executable");

    try buildClient(b, target, optimize);
}

fn buildClient(b: *std.Build, target: std.Build.ResolvedTarget, optimize: std.builtin.OptimizeMode) !void {
    const cl = b.step("client", "Build Darkplaces Client");

    const main_c = b.addTranslateC(.{
        .root_source_file = b.path("main.h"),
        .optimize = optimize,
        .target = target,
    });
    main_c.addIncludePath(b.path("./"));
    if (target.result.isMinGW()) {
        main_c.defineCMacro("WIN32", "0");
        main_c.defineCMacro("_WIN64", "0");
    }
    main_c.defineCMacro("__STDC_VERSION__", "201112L");
    main_c.defineCMacro("CONFIG_PEDANTIC", "0");
    main_c.defineCMacro("_DEFAULT_SOURCE", "0");
    main_c.defineCMacro("SSE", "0");
    main_c.defineCMacro("SSE2", "0");
    main_c.defineCMacro("CONFIG_MENU", "1");
    main_c.defineCMacro("DP_FREETYPE_STATIC", "0");
    main_c.defineCMacro("LINK_TO_ZLIB", "0");

    main_c.linkSystemLibrary("psapi", .{});
    main_c.linkSystemLibrary("wsock32", .{});
    main_c.linkSystemLibrary("ws2_32", .{});
    main_c.linkSystemLibrary("winmm", .{});

    const main_mod = b.addModule("darkplaces", .{
        .root_source_file = b.path("main_sdl.zig"),
        .target = target,
        .optimize = optimize,
        .link_libc = true,
        .imports = &.{
            .{
                .name = "c",
                .module = main_c.createModule(),
            },
        }
    });

    if (target.result.isMinGW()) {
        main_mod.addCMacro("WIN32", "0");
        main_mod.addCMacro("_WIN64", "0");
    }
    main_mod.addCMacro("CONFIG_PEDANTIC", "0");
    main_mod.addCMacro("_DEFAULT_SOURCE", "0");
    main_mod.addCMacro("SSE", "0");
    main_mod.addCMacro("SSE2", "0");
    main_mod.addCMacro("CONFIG_MENU", "1");
    main_mod.addCMacro("DP_FREETYPE_STATIC", "0");
    main_mod.addCMacro("LINK_TO_ZLIB", "0");
    main_mod.addIncludePath(b.path("./"));

    const exe = b.addExecutable(.{
        .name = custom_name orelse "darkplaces",
        .root_module = main_mod,
    });

    const c_files = try b.allocator.alloc([]const u8, client.len + common.len);
    for (client, 0..) |file, i| {
        c_files[i] = file;
    }
    for (common, 0..) |file, i| {
        c_files[client.len + i] = file;
    }

    for (c_files) |file| {
        main_mod.addCSourceFile(.{
            .file = b.path(file),
            .flags = &c_flags,
        });
    }

    main_mod.linkSystemLibrary("psapi", .{});
    main_mod.linkSystemLibrary("wsock32", .{});
    main_mod.linkSystemLibrary("ws2_32", .{});
    main_mod.linkSystemLibrary("winmm", .{});

    const translate_c = b.addTranslateC(.{
        .root_source_file = b.path("c.h"),
        .optimize = optimize,
        .target = target,
    });

    main_mod.addWin32ResourceFile(.{
        .file = b.path("darkplaces.rc"),
        .flags = &.{ "/D_UNICODE", "/DUNICODE" },
    });

    const sdl_dep = b.dependency("SDL2", .{
        .optimize = optimize,
        .target = target,
    });
    main_mod.linkLibrary(sdl_dep.artifact("SDL2"));
    main_mod.addIncludePath(sdl_dep.path("include"));
    main_c.addIncludePath(sdl_dep.path("include"));

    const freetype_dep = b.dependency("freetype", .{
        .optimize = optimize,
        .target = target,
    });
    main_mod.linkLibrary(freetype_dep.artifact("freetype"));
    main_mod.addIncludePath(freetype_dep.path("include"));

    const ogg_dep = b.dependency("libogg", .{
        .optimize = optimize,
        .target = target,
    });
    main_mod.linkLibrary(ogg_dep.artifact("ogg"));
    main_mod.addIncludePath(ogg_dep.path("include"));

    const vorbis_dep = b.dependency("libvorbis", .{
        .optimize = optimize,
        .target = target,
    });
    main_mod.linkLibrary(vorbis_dep.artifact("vorbis"));
    main_mod.addIncludePath(vorbis_dep.path("include"));

    const zlib_dep = b.dependency("zlib", .{
        .optimize = optimize,
        .target = target,
    });
    main_mod.linkLibrary(zlib_dep.artifact("zlib"));
    main_mod.addIncludePath(zlib_dep.path(""));

    const build_info_mod = b.addModule("build_info", .{
        .root_source_file = b.path("build_info.zig"),
        .target = target,
        .optimize = optimize,
        .link_libc = true,
    });
    build_info_mod.addIncludePath(b.path("./"));
    main_mod.addImport("build_info", build_info_mod);

    const build_info_lib = b.addLibrary(.{
        .name = "build_info",
        .root_module = build_info_mod,
        .linkage = .static,
    });
    main_mod.linkLibrary(build_info_lib);

    const args_mod = b.addModule("args", .{
        .root_source_file = b.path("args/args.zig"),
        .target = target,
        .optimize = optimize,
    });
    const args_obj = b.addObject(.{
        .name = "args",
        .root_module = args_mod,
    });
    main_mod.addObject(args_obj);

    const sys_mod = b.addModule("sys", .{
        .root_source_file = b.path("sys.zig"),
        .target = target,
        .optimize = optimize,
        .link_libc = true,
    });
    sys_mod.addIncludePath(b.path("./"));
    const sys_obj = b.addObject(.{
        .name = "sys",
        .root_module = sys_mod,
    });
    main_mod.addObject(sys_obj);

    const host_mod = b.addModule("host", .{
        .root_source_file = b.path("host.zig"),
        .target = target,
        .optimize = optimize,
        .link_libc = true,
        .imports = &.{
            .{
                .name = "c",
                .module = translate_c.createModule(),
            },
        },
    });
    host_mod.addIncludePath(b.path("./"));
    const host_obj = b.addObject(.{
        .name = "host",
        .root_module = host_mod,
    });
    main_mod.addObject(host_obj);

    const thread_mod = b.addModule("thread", .{
        .root_source_file = b.path("thread.zig"),
        .target = target,
        .optimize = optimize,
        .link_libc = true,
    });
    thread_mod.addIncludePath(b.path("./"));
    const thread_obj = b.addObject(.{
        .name = "thread",
        .root_module = thread_mod,
    });
    main_mod.addObject(thread_obj);

    const zvar_mod = b.addModule("zvar", .{
        .root_source_file = b.path("zigvar.zig"),
        .target = target,
        .optimize = optimize,
    });
    zvar_mod.addIncludePath(b.path("./"));
    main_mod.addImport("zvar", zvar_mod);

    b.installArtifact(exe);
    cl.dependOn(b.getInstallStep());

    const run = b.addRunArtifact(exe);
    if (base_dir != null) {
        run.addArg("-basedir");
        run.addArg(base_dir.?);
    }
    if (game != null) {
        run.addArg("-game");
        run.addArg(game.?);
    }
    const run_step = b.step("run_client", "Run Darkplaces Client");
    run_step.dependOn(&run.step);
}

const c_flags = [_][]const u8{
    "-std=c17",
    "-Werror=vla",
    "-Wc++-compat",
    "-Wwrite-strings",
    "-Wshadow",
    "-Wold-style-definition",
    "-Wstrict-prototypes",
    "-Wsign-compare",
    "-Wdeclaration-after-statement",
    "-Wmissing-prototypes",
    "-Winline",
    "-Werror=implicit-function-declaration",
    "-O1",
    "-fno-omit-frame-pointer",
    "-fno-sanitize=undefined",
    "-pedantic",
};

const common = [_][]const u8{
    "bih.c",
    "crypto.c",
    "cd_shared.c",
    "cl_cmd.c",
    "cl_collision.c",
    "cl_demo.c",
    "cl_ents.c",
    "cl_ents4.c",
    "cl_ents5.c",
    "cl_ents_nq.c",
    "cl_ents_qw.c",
    "cl_input.c",
    "cl_main.c",
    "cl_parse.c",
    "cl_particles.c",
    "cl_screen.c",
    "cl_video.c",
    "cl_video_libavw.c",
    "clvm_cmds.c",
    "cmd.c",
    "collision.c",
    "com_crc16.c",
    "com_ents.c",
    "com_ents4.c",
    "com_game.c",
    "com_infostring.c",
    "com_msg.c",
    "common.c",
    "console.c",
    "csprogs.c",
    "curves.c",
    "cvar.c",
    "dpvsimpledecode.c",
    "filematch.c",
    "fractalnoise.c",
    "fs.c",
    "ft2.c",
    "utf8lib.c",
    "gl_backend.c",
    "gl_draw.c",
    "gl_rmain.c",
    "gl_rsurf.c",
    "gl_textures.c",
    "hmac.c",
    "host.c",
    "image.c",
    "image_png.c",
    "jpeg.c",
    "keys.c",
    "lhnet.c",
    "libcurl.c",
    "mathlib.c",
    "matrixlib.c",
    "mdfour.c",
    "meshqueue.c",
    "mod_skeletal_animatevertices_sse.c",
    "mod_skeletal_animatevertices_generic.c",
    "model_alias.c",
    "model_brush.c",
    "model_shared.c",
    "model_sprite.c",
    "netconn.c",
    "palette.c",
    "phys.c",
    "polygon.c",
    "portals.c",
    "protocol.c",
    "prvm_cmds.c",
    "prvm_edict.c",
    "prvm_exec.c",
    "r_explosion.c",
    "r_lightning.c",
    "r_modules.c",
    "r_shadow.c",
    "r_sky.c",
    "r_sprites.c",
    "r_stats.c",
    "sbar.c",
    "sv_ccmds.c",
    "sv_demo.c",
    "sv_ents.c",
    "sv_ents4.c",
    "sv_ents5.c",
    "sv_ents_csqc.c",
    "sv_ents_nq.c",
    "sv_main.c",
    "sv_move.c",
    "sv_phys.c",
    "sv_save.c",
    "sv_send.c",
    "sv_user.c",
    "svbsp.c",
    "svvm_cmds.c",
    "sys_shared.c",
    "taskqueue.c",
    "vid_shared.c",
    "view.c",
    "wad.c",
    "world.c",
    "zone.c",
};

const client = [_][]const u8{
    "snd_main.c",
    "snd_mem.c",
    "snd_mix.c",
    "snd_ogg.c",
    "snd_sdl.c",
    "snd_wav.c",
    "sys_sdl.c",
    "vid_sdl.c",
    "menu.c",
    "mvm_cmds.c",
};
