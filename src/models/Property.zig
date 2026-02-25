const std = @import("std");
const basic_models = @import("basic_models.zig");
const Point2_f = basic_models.Point2_f;
const Scale2_f = basic_models.Scale2_f;
const Size_f = basic_models.Size_f;
const Radii_f = basic_models.Radii_f;

pub const Data = union(enum) {
    position: Point2_f,
    angle: f32,
    scale: Scale2_f,
    visible: bool,
    opacity: f32,
    locked: bool,

    size: Size_f,
    radii: Radii_f,
    end_point: Point2_f,

    points: std.ArrayList(Point2_f),

    /// Цвет заливки: u32 в формате 0xRRGGBBAA (R старший байт, A младший).
    fill_rgba: u32,
    /// Цвет обводки: u32 в формате 0xRRGGBBAA (R старший байт, A младший).
    stroke_rgba: u32,

    thickness: f32,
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
