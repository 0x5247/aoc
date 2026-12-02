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
        } else {
            if (num_str.len == 0) continue;

            const num = try std.fmt.parseInt(u32, num_str, 10);
            try ids.put(arena, num, (ids.get(num) orelse 0) + 1);
            num_str.len = 0;
        }
    }

    if (ids.count() == 0) return;

    {
        var ent = ids.entries;

        const SortCtx = struct {
            arr: std.MultiArrayList(ArrayHashMap(u32, u32).Data),

            pub fn lessThan(ctx: @This(), a_idx: usize, b_idx: usize) bool {
                const a = ctx.arr.items(.value)[a_idx];
                const b = ctx.arr.items(.value)[b_idx];

                return a < b;
            }
        };

        const sort_ctx: SortCtx = .{ .arr = ent };
        ent.sort(sort_ctx);

        const answer = ent.items(.key)[0] * ent.items(.key)[1] * ent.items(.key)[2];

        try stdout.interface.print("answer: {d}\n", .{answer});
    }

    try stdout.flush();
}
