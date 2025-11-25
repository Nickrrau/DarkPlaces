
pub const SysState = extern struct {
    argc: c_int,
    argv: [*c][*c]const u8,
    selffd: c_int,
    outfd: c_int,
    nicelevel: c_int,
    nicepossible: bool,
    isnice: bool,
};
