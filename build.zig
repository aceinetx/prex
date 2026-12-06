const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    // ----------------------------------------------------------

    const prexcore = b.addModule("prexcore", .{
        .root_source_file = b.path("prexcore/root.zig"),
        .target = target,
    });

    // ----------------------------------------------------------

    const prexd = b.addExecutable(.{
        .name = "prexd",
        .root_module = b.createModule(.{
            .root_source_file = b.path("prexd/root.zig"),
            .target = target,
            .optimize = optimize,
            .imports = &.{
                .{ .name = "prexcore", .module = prexcore },
            },
        }),
    });

    b.installArtifact(prexd);

    {
        const run_step = b.step("daemon", "Run the daemon app");

        const run_cmd = b.addRunArtifact(prexd);
        run_step.dependOn(&run_cmd.step);

        run_cmd.step.dependOn(b.getInstallStep());

        run_cmd.addPassthruArgs();
    }

    // ----------------------------------------------------------

    const prex = b.addExecutable(.{
        .name = "prex",
        .root_module = b.createModule(.{
            .root_source_file = b.path("prex/root.zig"),
            .target = target,
            .optimize = optimize,
            .imports = &.{
                .{ .name = "prexcore", .module = prexcore },
            },
        }),
    });

    b.installArtifact(prex);

    {
        const run_step = b.step("cli", "Run the cli app");

        const run_cmd = b.addRunArtifact(prex);
        run_step.dependOn(&run_cmd.step);

        run_cmd.step.dependOn(b.getInstallStep());

        run_cmd.addPassthruArgs();
    }

    // ----------------------------------------------------------

    const check_step = b.step("check", "Check");
    check_step.dependOn(&prexd.step);
    check_step.dependOn(&prex.step);
}
