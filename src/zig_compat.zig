//! File access and program start-up that compile on Zig 0.14 through 0.16.
//!
//! Zig 0.16 moved file access from `std.fs` to `std.Io` and passes command-line
//! arguments to `main` instead of reading them from a global. The library, tests,
//! examples and debug tools go through this file, so the version checks live here only.

const std = @import("std");
const Allocator = std.mem.Allocator;

/// True on Zig versions before 0.16.
const has_fs_cwd = @hasDecl(std.fs, "cwd");

/// The size in bytes of the regular file at `path`, or null when `path` is something
/// else, such as a device, whose contents may never end.
pub fn regularFileSize(path: []const u8) !?u64 {
    if (comptime has_fs_cwd) {
        const stat = try std.fs.cwd().statFile(path);
        return if (stat.kind == .file) stat.size else null;
    }
    var threaded: std.Io.Threaded = .init_single_threaded;
    const stat = try std.Io.Dir.cwd().statFile(threaded.io(), path, .{});
    return if (stat.kind == .file) stat.size else null;
}

/// Reads the whole file at `path`. Caller owns the returned slice.
/// A file longer than `max_bytes` is an error.
pub fn readFileAlloc(allocator: Allocator, path: []const u8, max_bytes: usize) ![]u8 {
    if (comptime has_fs_cwd) {
        return std.fs.cwd().readFileAlloc(allocator, path, max_bytes);
    }
    var threaded: std.Io.Threaded = .init_single_threaded;
    // The 0.16 limit is an error when reached, the 0.15 one only when exceeded.
    const limit: std.Io.Limit = .limited(max_bytes +| 1);
    return std.Io.Dir.cwd().readFileAlloc(threaded.io(), path, allocator, limit);
}

/// Creates the file at `path`, or empties it when it exists.
/// Caller must call `close`.
pub fn createFile(path: []const u8) !OutputFile {
    if (comptime has_fs_cwd) {
        return .{ .file = try std.fs.cwd().createFile(path, .{}) };
    }
    var threaded: std.Io.Threaded = .init_single_threaded;
    return .{ .file = try std.Io.Dir.cwd().createFile(threaded.io(), path, .{}) };
}

/// A file opened for writing by `createFile`.
pub const OutputFile = struct {
    file: if (has_fs_cwd) std.fs.File else std.Io.File,

    /// Appends `bytes` to the file.
    pub fn writeAll(self: OutputFile, bytes: []const u8) !void {
        if (comptime has_fs_cwd) {
            return self.file.writeAll(bytes);
        }
        var threaded: std.Io.Threaded = .init_single_threaded;
        return self.file.writeStreamingAll(threaded.io(), bytes);
    }

    pub fn close(self: OutputFile) void {
        if (comptime has_fs_cwd) {
            return self.file.close();
        }
        var threaded: std.Io.Threaded = .init_single_threaded;
        self.file.close(threaded.io());
    }
};

/// Command-line arguments, the program name first.
pub const Args = []const [:0]const u8;

/// Wraps `run` in the `main` this Zig version expects. `run` gets a leak-checking
/// allocator and the arguments, which stay valid until it returns.
///
/// Usage: `pub const main = zig_compat.Program(run).main;`
pub fn Program(comptime run: fn (Allocator, Args) anyerror!void) type {
    if (@hasDecl(std.process, "Init")) {
        return struct {
            pub fn main(init: std.process.Init.Minimal) !void {
                var gpa: std.heap.DebugAllocator(.{}) = .init;
                defer _ = gpa.deinit();

                var arena = std.heap.ArenaAllocator.init(gpa.allocator());
                defer arena.deinit();

                try run(gpa.allocator(), try init.args.toSlice(arena.allocator()));
            }
        };
    }
    return struct {
        pub fn main() !void {
            var gpa: std.heap.DebugAllocator(.{}) = .init;
            defer _ = gpa.deinit();

            const args = try std.process.argsAlloc(gpa.allocator());
            defer std.process.argsFree(gpa.allocator(), args);

            try run(gpa.allocator(), args);
        }
    };
}

test "createFile then readFileAlloc round-trips up to the limit" {
    const allocator = std.testing.allocator;
    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();

    const path = try std.fmt.allocPrint(allocator, ".zig-cache/tmp/{s}/out.bin", .{tmp.sub_path});
    defer allocator.free(path);

    {
        const file = try createFile(path);
        defer file.close();
        try file.writeAll("abc");
        try file.writeAll("def");
    }

    const contents = try readFileAlloc(allocator, path, 6);
    defer allocator.free(contents);
    try std.testing.expectEqualStrings("abcdef", contents);

    const too_long = if (has_fs_cwd) error.FileTooBig else error.StreamTooLong;
    try std.testing.expectError(too_long, readFileAlloc(allocator, path, 5));
}
