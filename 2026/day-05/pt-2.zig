const std = @import("std");

var main_memory: [4096 * 1024]u8 = @splat(0);

pub fn main() !void {
    var io_impl: std.Io.Threaded = .init_single_threaded;
    var fba_impl: std.heap.FixedBufferAllocator = .init(&main_memory);

    const io = io_impl.io();
    const fba = fba_impl.allocator();

    var stdout = std.Io.File.writer(.stdout(), io, try fba.alloc(u8, 4096));

    const buttons = blk: {
        const stdin: std.Io.File = .stdin();

        const buf = fba_impl.buffer[fba_impl.end_index..];
        const len = try stdin.readPositionalAll(io, buf, 0);

        fba_impl.end_index += len;

        const raw_input = buf[0..len];

        var btn_list: std.ArrayList(Button) = .empty;

        var off: usize = 0;
        while (off < len) {
            const start = std.mem.findScalarPos(u8, raw_input, off, '[') orelse break;
            const end = std.mem.findScalarPos(u8, raw_input, off, ']') orelse break;

            off = end + 1;

            try btn_list.append(fba, try .parse(raw_input[start + 1..end]));
        }

        break :blk try btn_list.toOwnedSlice(fba);
    };

    const cook_time = try calculate(fba, buttons);

    try stdout.interface.print("answer: {d}\n", .{cook_time});
    try stdout.flush();
}

fn calculate(allocator: std.mem.Allocator, buttons: []const Button) !usize {
    var set: std.AutoHashMapUnmanaged(usize, void) = .empty;
    defer set.deinit(allocator);

    try getPossibleValues(allocator, buttons, &set, 0);

    var total: usize = 0;

    var iter = set.keyIterator();

    while (iter.next()) |num| {
        total += num.*;
    }

    return total;
}

fn getPossibleValues(allocator: std.mem.Allocator, buttons: []const Button, set: *std.AutoHashMapUnmanaged(usize, void), num: usize) !void {
    for (buttons) |btn| {
        const cur = try btn.push(num);
        if (!set.contains(cur) and cur < 10000) {
            try set.put(allocator, cur, {});
            try getPossibleValues(allocator, buttons, set, cur);
        }
    }
}

const Button = union(enum) {
    append: []const u8,
    multiply: usize,
    divide: usize,
    replace: [2]u8,
    octal,
    backspace,

    pub fn parse(str: []const u8) !Button {
        if (std.mem.eql(u8, str, "oct")) {
            return .octal;
        } else if (std.mem.eql(u8, str, "bksp")) {
            return .backspace;
        } else if (std.mem.find(u8, str, "->")) |_| {
            return .{ .replace = .{ str[0], str[3] } };
        } else if (str[0] == '*') {
            return .{ .multiply = try std.fmt.parseUnsigned(usize, str[1..], 10) };
        } else if (str[0] == '/') {
            return .{ .divide = try std.fmt.parseUnsigned(usize, str[1..], 10) };
        } else {
            return .{ .append = str };
        }
    }

    pub fn push(this: Button, num: usize) !usize {
        var buffer: [64]u8 = undefined;

        return switch (this) {
            .append => |str| blk: {
                const len = std.fmt.printInt(&buffer, num, 10, .lower, .{});
                @memcpy(buffer[len..][0..str.len], str);

                break :blk try std.fmt.parseUnsigned(usize, buffer[0..len + str.len], 10);
            },
            .multiply => |n| num * n,
            .divide => |n| @divFloor(num, n),
            .replace => |ab| blk: {
                const len = std.fmt.printInt(&buffer, num, 10, .lower, .{});
                const num_str = buffer[0..len];

                std.mem.replaceScalar(u8, num_str, ab[0], ab[1]);

                break :blk std.fmt.parseUnsigned(usize, num_str, 10) catch unreachable;
            },
            .octal => blk: {
                const len = std.fmt.printInt(&buffer, num, 8, .lower, .{});
                const octal_str = buffer[0..len];

                break :blk std.fmt.parseUnsigned(usize, octal_str, 10) catch unreachable;
            },
            .backspace => @divFloor(num, 10),
        };
    }
};
