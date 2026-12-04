const std = @import("std");

const Map = struct {
    area: [*]const Surface,
    len: usize,

    pub const Surface = enum(u8) {
        tree = '#',
        plain = '.',
    };

    pub const Pos = struct {
        x: usize,
        y: usize,

        pub fn new(x: usize, y: usize) Pos {
            return .{ .x = x, .y = y };
        }

        pub fn add(a: Pos, b: Pos) Pos {
            return .{ .x = a.x +% b.x, .y = a.y +% b.y };
        }

        pub fn sub(a: Pos, b: Pos) Pos {
            return .{ .x = a.x -% b.x, .y = a.y -% b.y };
        }

        pub fn flip(this: Pos) Pos {
            return .{ .x = this.y, .y = this.x };
        }

        pub fn format(this: Pos, w: *std.Io.Writer) !void {
            try w.print("x: {[x]d}, y: {[y]d}", this);
        }
    };

    pub fn isTreeAt(this: Map, pos: Pos) bool {
        return (pos.x < this.len and pos.y < this.len) and
            this.area[pos.y * this.len + pos.x] == .tree;
    }
};

var main_memory: [4096 * 1024]u8 = @splat(0);

pub fn main() !void {
    var io_impl: std.Io.Threaded = .init_single_threaded;
    var fba_impl: std.heap.FixedBufferAllocator = .init(&main_memory);

    const io = io_impl.io();
    const fba = fba_impl.allocator();

    var stdin = std.Io.File.reader(.stdin(), io, try fba.alloc(u8, 4096));
    var stdout = std.Io.File.writer(.stdout(), io, try fba.alloc(u8, 4096));

    var area: std.ArrayList(Map.Surface) = .empty;

    var width: usize = 0;
    var current_row_width: usize = 0;

    while (true) {
        const c = stdin.interface.takeByte() catch |err| {
            if (err == error.EndOfStream) break;
            return err;
        };

        switch (c) {
            '.', '#' => {
                try area.append(fba, @fromBackingInt(@intCast(c)));
                current_row_width += 1;
            },
            '\n' => if (current_row_width != 0) {
                if (width == 0) {
                    width = current_row_width;
                } else if (width != current_row_width) {
                    @panic("the map is not a quad");
                }

                current_row_width = 0;
            },
            else => continue,
        }
    }

    if (width * width != area.items.len) @panic("map is not square");

    const map: Map = .{ .area = area.items.ptr, .len = width };

    const answer = countSquares(map, (try fba.alloc(usize, width)).ptr);

    try stdout.interface.print("answer: {d}\n", .{answer});
    try stdout.flush();
}

fn countSquares(map: Map, row_trees_buffer: [*]usize) usize {
    var count: usize = 0;

    var row_trees: []usize = &.{};
    row_trees.ptr = row_trees_buffer;

    var pos: Map.Pos = .new(0, 0);
    while (pos.y < map.len) {
        defer {
            pos.y += 1;
            row_trees.len = 0;
            pos.x = 0;
        }

        while (pos.x < map.len) : (pos.x += 1) {
            if (map.isTreeAt(pos)) {
                row_trees.len += 1;
                row_trees[row_trees.len - 1] = pos.x;
            }
        }

        if (row_trees.len < 2) continue;

        for (0..row_trees.len - 1) |idx| {
            const x0 = row_trees[idx];

            for (idx + 1..row_trees.len) |id2| {
                const x1 = row_trees[id2];

                const y = pos.y + (x1 - x0);

                const condition = map.isTreeAt(.new(x0, y)) and map.isTreeAt(.new(x1, y));
                count += @intFromBool(condition);
            }
        }
    }

    pos.y = 0;

    while (pos.y < map.len) {
        defer {
            pos.y += 1;
            pos.x = 0;
        }

        while (pos.x < map.len) : (pos.x += 1) {
            if (!map.isTreeAt(pos)) continue;

            var off: Map.Pos = .new(1, 1);
            while (pos.y + off.y < map.len) : (off.y += 1) {
                off.x = 1;

                while (pos.x + off.x < map.len) : (off.x += 1) {
                    var c: [3]Map.Pos = undefined;

                    c[0] = pos.add(off);
                    c[1] = .new(c[0].x -% off.y, c[0].y +% off.x);
                    c[2] = c[1].sub(off);

                    const condition =
                        map.isTreeAt(c[0]) and map.isTreeAt(c[1]) and map.isTreeAt(c[2]);

                    count += @intFromBool(condition);
                }
            }
        }
    }

    return count;
}
