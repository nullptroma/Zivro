const std = @import("std");
const builtin = @import("builtin");
const dvui = @import("dvui");
const Document = @import("models/Document.zig");
const RenderEngine = @import("render/RenderEngine.zig").RenderEngine;
const ImageRect = @import("models/rasterization_models.zig").ImageRect;
const Size = dvui.Size;
const Color = dvui.Color;

const Canvas = @This();

allocator: std.mem.Allocator,
texture: ?dvui.Texture = null,
size: Size = .{ .w = 800, .h = 600 },
pos: dvui.Point = dvui.Point{ .x = 0, .y = 0 },
scroll: dvui.ScrollInfo = .{
    .vertical = .auto,
    .horizontal = .auto,
},
native_scaling: bool = false,
gradient_start: Color.PMA = .{ .r = 0, .g = 0, .b = 0, .a = 255 },
gradient_end: Color.PMA = .{ .r = 255, .g = 255, .b = 255, .a = 255 },
document: ?*Document = null,
render_engine: RenderEngine,
_visible_rect: ?ImageRect = null,
_zoom: f32 = 1,

pub fn init(allocator: std.mem.Allocator, engine: RenderEngine) Canvas {
    return .{
        .allocator = allocator,
        .render_engine = engine,
    };
}

pub fn deinit(self: *Canvas) void {
    if (self.texture) |texture| {
        dvui.Texture.destroyLater(texture);
        self.texture = null;
    }
}

/// Заполнить canvas градиентом
pub fn redrawExample(self: *Canvas) !void {
    const full = self.getScaledImageSize();

    const vis: ImageRect = self._visible_rect orelse ImageRect{ .x = 0, .y = 0, .w = 0, .h = 0 };

    if (vis.w == 0 or vis.h == 0) {
        if (self.texture) |tex| {
            dvui.Texture.destroyLater(tex);
            self.texture = null;
        }
        return;
    }

    const new_texture = self.render_engine.example(.{ .w = full.w, .h = full.h }, vis) catch null;

    if (new_texture) |tex| {
        // Удалить старую текстуру
        if (self.texture) |old_tex| {
            dvui.Texture.destroyLater(old_tex);
        }

        self.texture = tex;
    }
}

// Ресетнуть example изображение в renderEngine
pub fn exampleReset(self: *Canvas) !void {
    self.render_engine.exampleReset();
    try self.redrawExample();
}

pub fn setZoom(self: *Canvas, value: f32) void {
    self._zoom = @max(value, 0.01);
}

pub fn addZoom(self: *Canvas, value: f32) void {
    self._zoom += value;
    self._zoom = @max(self._zoom, 0.01);
}

pub fn getScaledImageSize(self: Canvas) ImageRect {
    return .{
        .x = @intFromFloat(self.pos.x),
        .y = @intFromFloat(self.pos.y),
        .w = @intFromFloat(self.size.w * self._zoom),
        .h = @intFromFloat(self.size.h * self._zoom),
    };
}

/// Обновить видимую часть изображения (в пикселях холста) и сохранить в `visible_rect`.
///
/// `viewport` и `scroll_offset` ожидаются в *physical* пикселях (т.е. уже умноженные на windowNaturalScale).
///
/// После обновления (или если текстуры ещё нет) перерисовывает текстуру, чтобы она содержала только видимую часть.
pub fn updateVisibleImageRect(self: *Canvas, viewport: dvui.Rect, scroll_offset: dvui.Point) !void {
    const next = computeVisibleImageRect(self.*, viewport, scroll_offset);
    var changed = false;
    if (self._visible_rect) |vis| {
        changed |= next.x != vis.x or next.y != vis.y or next.w != vis.w or next.h != vis.h;
    }
    self._visible_rect = next;
    if (changed or self.texture == null) {
        try self.redrawExample();
    }
}

fn computeVisibleImageRect(self: Canvas, viewport: dvui.Rect, scroll_offset: dvui.Point) ImageRect {
    const image_rect = self.getScaledImageSize();

    const img_w_f: f32 = @floatFromInt(image_rect.w);
    const img_h_f: f32 = @floatFromInt(image_rect.h);

    const view_left: f32 = scroll_offset.x;
    const view_top: f32 = scroll_offset.y;
    const view_right: f32 = scroll_offset.x + viewport.w;
    const view_bottom: f32 = scroll_offset.y + viewport.h;

    const img_left: f32 = @floatFromInt(image_rect.x);
    const img_top: f32 = @floatFromInt(image_rect.y);
    const img_right: f32 = img_left + img_w_f;
    const img_bottom: f32 = img_top + img_h_f;

    const inter_left: f32 = @max(view_left, img_left);
    const inter_top: f32 = @max(view_top, img_top);
    const inter_right: f32 = @min(view_right, img_right);
    const inter_bottom: f32 = @min(view_bottom, img_bottom);

    if (inter_right <= inter_left or inter_bottom <= inter_top) {
        return .{ .x = 0, .y = 0, .w = 0, .h = 0 };
    }

    // Переводим из координат контента в локальные координаты картинки
    const local_x0: f32 = inter_left - img_left;
    const local_y0: f32 = inter_top - img_top;
    const local_x1: f32 = inter_right - img_left;
    const local_y1: f32 = inter_bottom - img_top;

    // Консервативно округляем до пикселей: начало вниз (floor), конец вверх (ceil)
    const x0_u32: u32 = floatToClampedU32(@floor(local_x0), image_rect.w);
    const y0_u32: u32 = floatToClampedU32(@floor(local_y0), image_rect.h);
    const x1_u32: u32 = floatToClampedU32(@ceil(local_x1), image_rect.w);
    const y1_u32: u32 = floatToClampedU32(@ceil(local_y1), image_rect.h);

    const out: ImageRect = .{
        .x = x0_u32,
        .y = y0_u32,
        .w = if (x1_u32 > x0_u32) x1_u32 - x0_u32 else 0,
        .h = if (y1_u32 > y0_u32) y1_u32 - y0_u32 else 0,
    };

    return out;
}

fn floatToClampedU32(value: f32, max_inclusive: u32) u32 {
    if (max_inclusive == 0) return 0;
    if (value <= 0) return 0;
    const max_f: f32 = @floatFromInt(max_inclusive);
    if (value >= max_f) return max_inclusive;
    return @intFromFloat(value);
}
