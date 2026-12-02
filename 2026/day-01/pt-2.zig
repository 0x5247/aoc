const std = @import("std");

fn ArrayHashMap(comptime K: type, comptime V: type) type {
    return std.array_hash_map.Custom(K, V, std.array_hash_map.AutoContext(K), false);
}

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const arena = init.arena.allocator();

    var stdin_buffer: [4096]u8 = undefined;
    var stdin = std.Io.File.reader(.stdin(), io, &stdin_buffer);

    var stdout_buffer: [4096]u8 = undefined;
    var stdout = std.Io.File.writer(.stdout(), io, &stdout_buffer);

    var num_str: []u8 = blk: {
        var num_buf: [64]u8 = undefined;
        break :blk num_buf[0..0];
    };

    var ids: ArrayHashMap(u32, u32) = .empty;
    defer ids.deinit(arena);

    while (true) {
        const c = stdin.interface.takeByte() catch |err| {
            if (err == error.EndOfStream) break;
            return err;
        };

        if (c != '\n') {
            num_str.len += 1;
            std.debug.assert(num_str.len <= 64);
            num_str[num_str.len - 1] = c;
        } else if (num_str.len != 0) {
            const num = try std.fmt.parseInt(u32, num_str, 10);
            try ids.put(arena, num, (ids.get(num) orelse 0) + 1);
            num_str.len = 0;
        }
    }

    if (ids.count() == 0) return;

    var bottom: [3][2]u32 = @splat(.{ std.math.maxInt(u32), std.math.maxInt(u32) });

    {
        var iter = ids.iterator();

        while (iter.next()) |ent| {
            const key = ent.key_ptr.*;
            const value = ent.value_ptr.*;

            if (bottom[0][1] >= value) {
                bottom[2] = bottom[1];
                bottom[1] = bottom[0];
                bottom[0] = .{ key, value };
            } else if (bottom[1][1] >= value) {
                bottom[2] = bottom[1];
                bottom[1] = .{ key, value };
            } else if (bottom[2][1] >= value) {
                bottom[2] = .{ key, value };
            }
        }
    }

    const answer = bottom[0][0] * bottom[1][0] * bottom[2][0];
    try stdout.interface.print("answer: {d}\n", .{answer});

    try stdout.flush();
}
