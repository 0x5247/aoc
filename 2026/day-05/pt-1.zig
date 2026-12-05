const std = @import("std");

var main_memory: [4096 * 1024]u8 = @splat(0);

pub fn main() !void {
    var io_impl: std.Io.Threaded = .init_single_threaded;
    var fba_impl: std.heap.FixedBufferAllocator = .init(&main_memory);

    const io = io_impl.io();
    const fba = fba_impl.allocator();

    var stdin = std.Io.File.reader(.stdin(), io, try fba.alloc(u8, 4096));
    var stdout = std.Io.File.writer(.stdout(), io, try fba.alloc(u8, 4096));

    const input_buffer = try fba.alloc(u8, 128);
    var in_len: usize = 0;

    while (true) {
        const c = stdin.interface.takeByte() catch |err| {
            if (err == error.EndOfStream) break;
            return err;
        };

        if (std.ascii.isWhitespace(c)) {
            continue;
        }

        input_buffer[in_len] = c;
        in_len += 1;
    }

    const input = input_buffer[0..in_len];
    const cook_time = try calculate(fba, input);

    try stdout.interface.print("answer: {d}\n", .{cook_time});
    try stdout.flush();
}

fn calculate(allocator: std.mem.Allocator, input_str: []const u8) !usize {
    var iter0: ButtonsIterator = .{ .input_str = input_str };
    var iter1: ButtonsIterator = .{ .input_str = input_str };
    var iter2: ButtonsIterator = .{ .input_str = input_str };

    var arr: std.ArrayList(usize) = .empty;
    defer arr.deinit(allocator);

    while (iter0.next()) |btn0| {
        defer iter1.offset = 0;

        while (iter1.next()) |btn1| {
            defer iter2.offset = 0;

            while (iter2.next()) |btn2| {
                var cur: usize = 0;

                try pushButton(btn0, &cur);
                try pushButton(btn1, &cur);
                try pushButton(btn2, &cur);

                if (std.mem.findScalar(usize, arr.items, cur)) |_| {} else {
                    try arr.append(allocator, cur);
                }
            }
        }
    }

    var cook_time: usize = 0;

    for (arr.items) |n| {
        cook_time += n;
    }

    return cook_time;
}

const ButtonsIterator = struct {
    input_str: []const u8,
    offset: usize = 0,

    pub fn next(this: *@This()) ?[]const u8 {
        if (this.input_str.len <= this.offset) return null;

        const start = std.mem.findScalarPos(u8, this.input_str, this.offset, '[') orelse return null;
        const end = std.mem.findScalarPos(u8, this.input_str, this.offset, ']') orelse return null;

        this.offset = end + 1;

        return this.input_str[start + 1..end];
    }
};

fn pushButton(button: []const u8, cur: *usize) !void {
    var buffer: [64]u8 = undefined;

    if (std.mem.eql(u8, button, "oct")) {
        const len = std.fmt.printInt(&buffer, cur.*, 8, .lower, .{});
        const octal_str = buffer[0..len];

        cur.* = std.fmt.parseUnsigned(usize, octal_str, 10) catch unreachable;
    } else if (std.mem.eql(u8, button, "bksp")) {
        cur.* = @divFloor(cur.*, 10);
    } else if (std.mem.find(u8, button, "->")) |_| {
        const len = std.fmt.printInt(&buffer, cur.*, 10, .lower, .{});
        const cur_str = buffer[0..len];

        std.mem.replaceScalar(u8, cur_str, button[0], button[3]);

        cur.* = std.fmt.parseUnsigned(usize, cur_str, 10) catch unreachable;
    } else {
        switch (button[0]) {
            '*' => {
                const n = try std.fmt.parseUnsigned(usize, button[1..], 10);
                cur.* *= n;
            },
            '/' => {
                const n = try std.fmt.parseUnsigned(usize, button[1..], 10);
                cur.* = @divFloor(cur.*, n);
            },
            else => {
                const len = std.fmt.printInt(&buffer, cur.*, 10, .lower, .{});
                @memcpy(buffer[len..][0..button.len], button);

                cur.* = try std.fmt.parseUnsigned(usize, buffer[0..len + button.len], 10);
            },
        }
    }
}
