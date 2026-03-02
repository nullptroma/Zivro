const std = @import("std");
const Document = @import("../models/Document.zig");

pub fn saveToFile(doc: *const Document, path: []const u8) !void {
    var file = try std.fs.cwd().createFile(path, .{ .truncate = true });
    defer file.close();

    var buffer: [4096]u8 = undefined;
    var writer = file.writer(&buffer);

    try std.json.Stringify.value(
        doc,
        .{ .whitespace = .indent_2 },
        &writer.interface,
    );

    try writer.interface.flush();
}

pub fn loadFromFile(allocator: std.mem.Allocator, path: []const u8) !Document {
    var file = try std.fs.cwd().openFile(path, .{});
    defer file.close();

    const data = try file.readToEndAlloc(allocator, std.math.maxInt(usize));
    defer allocator.free(data);

    const parsed = try std.json.parseFromSlice(Document, allocator, data, .{ .parse_numbers = true });

    return parsed.value;
}
