const std = @import("std");
const basic_models = @import("basic_models.zig");
const Point2 = basic_models.Point2;
const Scale2 = basic_models.Scale2;
const Size = basic_models.Size;
const Radii = basic_models.Radii;

pub const Data = union(enum) {
    position: Point2,
    angle: f32,
    scale: Scale2,
    visible: bool,
    opacity: f32,
    locked: bool,

    size: Size,
    radii: Radii,
    end_point: Point2,

    points: std.ArrayList(Point2),

    fill_rgba: u32,
    stroke_rgba: u32,
};

pub const Property = struct {
    data: Data,

    pub fn deinit(self: *Property, allocator: std.mem.Allocator) void {
        switch (self.data) {
            .points => |*list| list.deinit(allocator),
            else => {},
        }
        self.* = undefined;
    }

    pub fn clone(self: Property, allocator: std.mem.Allocator) !Property {
        return switch (self.data) {
            .points => |list| .{
                .data = .{
                    .points = try list.clone(allocator),
                },
            },
            else => .{ .data = self.data },
        };
    }
};

const default_common_data: []const Data = .{
    .{ .position = .{ .x = 0, .y = 0 } },
    .{ .angle = 0 },
    .{ .scale = .{ .scale_x = 1, .scale_y = 1 } },
    .{ .visible = true },
    .{ .opacity = 1.0 },
    .{ .locked = false },
};

pub fn defaultCommonProperties() []const Data {
    return &default_common_data;
}

test "Property wrapper and Data" {
    const p = Property{ .data = .{ .opacity = 0.5 } };
    try std.testing.expect(p.data == .opacity);
    try std.testing.expect(p.data.opacity == 0.5);
}

test "common properties" {
    const common = defaultCommonProperties();
    try std.testing.expect(common[0] == .position);
    try std.testing.expect(common[0].position.x == 0);
    try std.testing.expect(common[2].visible == true);
}
