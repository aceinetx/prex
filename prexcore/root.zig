const std = @import("std");
const builtin = @import("builtin");

pub fn getSocketPath(allocator: std.mem.Allocator, environ_map: *const std.process.Environ.Map) ![]const u8 {
    const username = environ_map.get("USER") orelse "unknown";

    if (builtin.os.tag != .linux) {
        @compileError("getSocketPath currently only supports linux");
    }

    return try allocator.print("/tmp/prex_{s}.sock", .{username});
}

pub const getSelfPID: fn () i32 = switch (builtin.os.tag) {
    .linux => std.os.linux.getpid,
    else => @compileError("getSelfPID  currently only supports linux"),
};

pub const PacketTypes = enum(u8) {
    shutdown = 1,
    exec = 2,
    info = 3,
    _,
};
