const std = @import("std");
const prexcore = @import("prexcore");

const Context = struct {
    address: std.Io.net.UnixAddress,
    server: *std.Io.net.Server,
    listen: bool,
};

const HandleConnectionError = error{
    InvalidPacketType,
};

fn handleConnection(io: std.Io, gpa: std.mem.Allocator, context: *Context) !void {
    var arena = std.heap.ArenaAllocator.init(gpa);
    defer arena.deinit();

    var stream = try context.server.accept(io);
    defer stream.close(io);

    std.log.info("handleConnection begin", .{});
    defer std.log.info("handleConnection end", .{});

    var read_buf: [4096]u8 = undefined;
    var stream_reader = stream.reader(io, &read_buf);
    const reader: *std.Io.Reader = &stream_reader.interface;

    var write_buf: [4096]u8 = undefined;
    var stream_writer = stream.writer(io, &write_buf);
    const writer: *std.Io.Writer = &stream_writer.interface;

    const packet_type: prexcore.PacketTypes = @fromBackingInt(try reader.takeByte());

    switch (packet_type) {
        .shutdown => context.listen = false,
        .exec => {
            const arg_count = try reader.takeByte();
            var args: std.ArrayList([]const u8) = try .initCapacity(arena.allocator(), arg_count);

            std.log.info("spawn:", .{});

            for (0..arg_count) |_| {
                var s = try reader.takeDelimiterInclusive(0);
                s.len -= 1;

                const arg = try arena.allocator().dupe(u8, s);
                std.log.info("{s}", .{arg});
                try args.append(arena.allocator(), arg);
            }

            const result = std.process.spawn(io, .{
                .argv = args.items,
                .stdout = .inherit,
            }) catch |e| {
                std.log.err("spawn error: {}", .{e});

                try writer.writeByte(1);
                try writer.print("{}", .{e});
                return e;
            };

            const pid = result.id orelse undefined;
            try writer.writeInt(@TypeOf(pid), pid, .little);

            try writer.flush();

            std.log.info("-> {}", .{pid});
        },
        .info => {
            const pid = prexcore.getSelfPID();
            try writer.writeInt(@TypeOf(pid), pid, .little);

            try writer.flush();
        },
        _ => {
            return HandleConnectionError.InvalidPacketType;
        },
    }
}

pub fn main(init: std.process.Init) !void {
    defer std.log.info("daemon shutdown", .{});

    const path = try prexcore.getSocketPath(init.arena.allocator(), init.environ_map);

    std.Io.Dir.cwd().deleteFile(init.io, path) catch {};

    const address = try std.Io.net.UnixAddress.init(path);

    var server = try address.listen(init.io, .{});
    defer server.deinit(init.io);

    var context = Context{
        .address = address,
        .server = &server,
        .listen = true,
    };

    while (context.listen) {
        handleConnection(init.io, init.gpa, &context) catch |e| {
            std.log.err("handleConnection: {}", .{e});
        };
    }
}
