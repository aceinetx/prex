const std = @import("std");
const prexcore = @import("prexcore");

pub fn main(init: std.process.Init) !void {
    const path = try prexcore.getSocketPath(init.arena.allocator(), init.environ_map);

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const action = args[1];

    const io = init.io;
    const address = try std.Io.net.UnixAddress.init(path);

    var stream = try address.connect(io);
    defer stream.close(io);

    var read_buf: [4096]u8 = undefined;
    var stream_reader = stream.reader(io, &read_buf);
    const reader: *std.Io.Reader = &stream_reader.interface;
    _ = &reader;

    var write_buf: [4096]u8 = undefined;
    var stream_writer = stream.writer(io, &write_buf);
    const writer: *std.Io.Writer = &stream_writer.interface;

    if (std.mem.eql(u8, action, "shutdown")) {
        try writer.writeByte(@backingInt(prexcore.PacketTypes.shutdown));
        try writer.flush();
    } else if (std.mem.eql(u8, action, "exec")) {
        const exe_args = args[2..];
        if (exe_args.len == 0) {
            std.log.err("no args provided", .{});
            return;
        }

        if (exe_args.len > std.math.maxInt(u8)) {
            std.log.err("args too large (they don't fit in a byte)", .{});
            return;
        }

        try writer.writeByte(@backingInt(prexcore.PacketTypes.exec));
        try writer.writeByte(@intCast(exe_args.len));
        for (exe_args) |arg| {
            _ = try writer.write(arg);
            try writer.writeByte(0);
        }

        try writer.flush();

        const pid = try reader.takeInt(std.process.Child.Id, .little);
        std.log.info("[{}] process spawned successfully", .{pid});
    } else if (std.mem.eql(u8, action, "info")) {
        try writer.writeByte(@backingInt(prexcore.PacketTypes.info));
        try writer.flush();

        const pid = try reader.takeInt(@typeInfo(@TypeOf(prexcore.getSelfPID)).@"fn".return_type.?, .little);
        std.log.info("daemon pid: {}", .{pid});
    } else {
        std.log.err("unknown action: {s}", .{action});
    }
}
