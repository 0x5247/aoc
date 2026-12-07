const std = @import("std");

pub fn main() !void {
    var io_impl: std.Io.Threaded = .init_single_threaded;
    const io = io_impl.io();

    const gpa = std.heap.smp_allocator;

    var stdout_buffer: [4096]u8 = undefined;
    var stdout = std.Io.File.writer(.stdout(), io, &stdout_buffer);

    const raw_input = blk: {
        const state = struct {
            var input_buffer: [1 << 16]u8 = @splat(0);
        };
        const stdin: std.Io.File = .stdin();
        const len = try stdin.readPositionalAll(io, &state.input_buffer, 0);

        break :blk state.input_buffer[0..len];
    };

    var map: std.StringHashMap(Location) = .init(gpa);
    defer map.deinit();

    var iter = std.mem.tokenizeScalar(u8, raw_input, '\n');
    while (iter.next()) |loc| {
        const name = loc[0 .. std.mem.findScalar(u8, loc, ' ') orelse return error.Impossible];
        const vague_location = loc[name.len + 1 ..];

        try map.put(name, .parse(vague_location));
    }

    const shovel = map.getPtr("SHOVEL") orelse @panic("blame the elves for not bringing a shovel");

    _ = shovel.find(&map);

    try stdout.interface.print("SHOVEL is {f}\n", .{shovel.*});
    try stdout.flush();
}

const Location = union(enum) {
    absolute: Pos,
    relative: struct {
        from: []const u8,
        off: Pos,
    },
    between: [2][]const u8,

    const Pos = struct {
        x: isize,
        y: isize,

        pub fn parse(str: []const u8) Pos {
            const delim = std.mem.findScalar(u8, str, ',') orelse @panic("impossible");

            const x_str = str[0..delim];
            const y_str = str[delim + 1 ..];

            return .{
                .x = std.fmt.parseInt(isize, x_str, 10) catch |err| @panic(@errorName(err)),
                .y = std.fmt.parseInt(isize, y_str, 10) catch |err| @panic(@errorName(err)),
            };
        }

        pub fn add(a: Pos, b: Pos) Pos {
            return .{ .x = a.x + b.x, .y = a.y + b.y };
        }

        pub fn between(a: Pos, b: Pos) Pos {
            const p = add(a, b);
            return .{ .x = @divTrunc(p.x, 2), .y = @divTrunc(p.y, 2) };
        }

        pub fn format(this: Pos, w: *std.Io.Writer) !void {
            try w.print("{[x]d},{[y]d}", this);
        }
    };

    pub fn parse(str: []const u8) Location {
        var iter = std.mem.tokenizeScalar(u8, str, ' ');

        _ = iter.next().?; // "is"

        const word = iter.next().?;

        if (std.mem.eql(u8, word, "at")) {
            return .{
                .absolute = .parse(iter.next().?),
            };
        } else if (std.mem.eql(u8, word, "between")) {
            const a = iter.next().?;
            _ = iter.next().?; // "and"
            const b = iter.next().?;

            return .{
                .between = .{ a, b },
            };
        } else {
            const off: Pos = .parse(word);

            _ = iter.next().?; // "from"

            return .{
                .relative = .{
                    .from = iter.next().?,
                    .off = off,
                },
            };
        }
    }

    pub fn find(this: *@This(), map: *std.StringHashMap(Location)) Pos {
        switch (this.*) {
            .absolute => |pos| return pos,
            .relative => |val| {
                const from = map.getPtr(val.from) orelse @panic("we have a prolem");

                const pos: Pos = .add(from.find(map), val.off);

                this.* = .{ .absolute = pos };

                return pos;
            },
            .between => |val| {
                const a = map.getPtr(val[0]) orelse @panic("we have a problem");
                const b = map.getPtr(val[1]) orelse @panic("we have a problem");

                const pos: Pos = .between(a.find(map), b.find(map));

                this.* = .{ .absolute = pos };

                return pos;
            },
        }
    }

    pub fn format(this: @This(), w: *std.Io.Writer) !void {
        switch (this) {
            .absolute => |val| try w.print("at {f}", .{val}),
            .relative => |val| try w.print("{f} from {s}", .{ val.off, val.from }),
            .between => |val| try w.print("between {s} and {s}", .{ val[0], val[1] }),
        }
    }
};
