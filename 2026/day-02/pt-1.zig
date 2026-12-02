const std = @import("std");

const pattern = "roygbv";

pub fn main(init: std.process.Init) !void {
    const io = init.io;

    var stdin_buffer: [4096]u8 = undefined;
    var stdin = std.Io.File.reader(.stdin(), io, &stdin_buffer);

    var stdout_buffer: [4096]u8 = undefined;
    var stdout = std.Io.File.writer(.stdout(), io, &stdout_buffer);

    var pos: usize = 0;

    while (true) {
        const c = stdin.interface.takeByte() catch |err| {
            if (err == error.EndOfStream) break;
            return err;
        };

        if (std.mem.findScalar(u8, pattern, c) == null) continue;

        if (c == pattern[pos % pattern.len]) {
            pos += pattern.len;
            continue;
        }

        while (c != pattern[pos % pattern.len]) pos += 1;
    }

    try stdout.interface.print("answer: {d}\n", .{pos});
    try stdout.flush();
}
