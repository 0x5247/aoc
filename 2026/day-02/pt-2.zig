const std = @import("std");

const pattern: [:0]const u8 = "roygbv";

fn dist(a_idx: usize, b_idx: usize) usize {
    if (a_idx == b_idx) return pattern.len;

    var pos = a_idx;
    while (pos % pattern.len != b_idx) pos += 1;

    return pos - a_idx;
}

pub fn main(init: std.process.Init) !void {
    const io = init.io;

    var stdin_buffer: [4096]u8 = undefined;
    var stdin = std.Io.File.reader(.stdin(), io, &stdin_buffer);

    var stdout_buffer: [4096]u8 = undefined;
    var stdout = std.Io.File.writer(.stdout(), io, &stdout_buffer);

    var input_count: [pattern.len]usize = @splat(0);

    while (true) {
        const c = stdin.interface.takeByte() catch |err| {
            if (err == error.EndOfStream) break;
            return err;
        };

        input_count[std.mem.findScalar(u8, pattern, c) orelse continue] += 1;
    }

    var pos: usize = 0;
    var cur: usize = 0;

    for (0..pattern.len) |i| {
        const idx = (pattern.len - i) % pattern.len;
        if (input_count[idx] != 0) {
            pos += dist(cur, idx);
            pos += (input_count[idx] - 1) * pattern.len;
            cur = idx;
        }
    }

    try stdout.interface.print("answer: {d}\n", .{pos});
    try stdout.flush();
}
