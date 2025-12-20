const std = @import("std");
const builtin = @import("builtin");
const dvui = @import("dvui");
const Size = dvui.Size;
const Color = dvui.Color;

const Canvas = @This();

pub const ImageRect = struct {
    x: u32,
    y: u32,
    w: u32,
    h: u32,
};

allocator: std.mem.Allocator,
texture: ?dvui.Texture = null,
size: Size = .{ .w = 800, .h = 600 },
pos: dvui.Point = dvui.Point{ .x = 0, .y = 0 },
scroll: dvui.ScrollInfo = .{
    .vertical = .auto,
    .horizontal = .auto,
    // .virtual_size = .{ .w = 2000, .h = 2000 },
},
zoom: f32 = 1,
gradient_start: Color.PMA = .{ .r = 0, .g = 0, .b = 0, .a = 255 },
gradient_end: Color.PMA = .{ .r = 255, .g = 255, .b = 255, .a = 255 },

pub fn init(allocator: std.mem.Allocator) Canvas {
    return .{ .allocator = allocator };
}

pub fn deinit(self: *Canvas) void {
    if (self.texture) |texture| {
        dvui.Texture.destroyLater(texture);
        self.texture = null;
    }
}

/// Заполнить canvas градиентом
pub fn redrawGradient(self: *Canvas) !void {
    const size = self.getScaledImageSize();
    const width: u32 = size.w;
    const height: u32 = size.h;

    // Выделить буфер пиксельных данных
    const pixels = try self.allocator.alloc(Color.PMA, @as(usize, width) * height);
    defer self.allocator.free(pixels);

    var y: u32 = 0;
    while (y < height) : (y += 1) {
        var x: u32 = 0;
        while (x < width) : (x += 1) {
            const factor = (@as(f32, @floatFromInt(x)) / @as(f32, @floatFromInt(width - 1)) + @as(f32, @floatFromInt(y)) / @as(f32, @floatFromInt(height - 1))) / 2;
            const r = @as(u8, @intFromFloat(@as(f32, @floatFromInt(self.gradient_start.r)) + factor * (@as(f32, @floatFromInt(self.gradient_end.r)) - @as(f32, @floatFromInt(self.gradient_start.r)))));
            const g = @as(u8, @intFromFloat(@as(f32, @floatFromInt(self.gradient_start.g)) + factor * (@as(f32, @floatFromInt(self.gradient_end.g)) - @as(f32, @floatFromInt(self.gradient_start.g)))));
            const b = @as(u8, @intFromFloat(@as(f32, @floatFromInt(self.gradient_start.b)) + factor * (@as(f32, @floatFromInt(self.gradient_end.b)) - @as(f32, @floatFromInt(self.gradient_start.b)))));
            pixels[y * width + x] = .{ .r = r, .g = g, .b = b, .a = 255 };
        }
    }

    // Удалить старую текстуру
    if (self.texture) |tex| {
        dvui.Texture.destroyLater(tex);
    }

    // Создать новую текстуру из пиксельных данных
    self.texture = try dvui.textureCreate(pixels, width, height, .nearest);
}

/// Заполнить canvas случайным градиентом
pub fn fillRandomGradient(self: *Canvas) !void {
    // Сгенерировать случайные цвета градиента
    var prng = std.Random.DefaultPrng.init(@intCast(std.time.microTimestamp()));
    const random = prng.random();
    self.gradient_start = Color.PMA{ .r = random.int(u8), .g = random.int(u8), .b = random.int(u8), .a = 255 };
    self.gradient_end = Color.PMA{ .r = random.int(u8), .g = random.int(u8), .b = random.int(u8), .a = 255 };

    try self.redrawGradient();
}

pub fn addZoom(self: *Canvas, value: f32) void {
    self.zoom += value;
    self.zoom = @max(self.zoom, 0.01);
}

pub fn getScaledImageSize(self: Canvas) ImageRect {
    return .{
        .x = @intFromFloat(self.pos.x),
        .y = @intFromFloat(self.pos.y),
        .w = @intFromFloat(self.size.w * self.zoom),
        .h = @intFromFloat(self.size.h * self.zoom),
    };
}

/// Видимая часть изображения, которую реально видит пользователь.
///
/// Возвращает прямоугольник в координатах изображения (пиксели).
///
/// Важно: функция НЕ зависит от `texture` и может вызываться до её создания.
/// Параметры:
/// - `viewport`: размер видимой области scroll-area (x/y игнорируются)
/// - `scroll_offset`: текущий scroll (виртуальные координаты контента)
pub fn getVisibleImageRect(self: Canvas, viewport: dvui.Rect, scroll_offset: dvui.Point) ImageRect {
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
        if (builtin.mode == .Debug) {
            std.debug.print("  -> no intersection, return empty\n", .{});
        }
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

/// Отобразить canvas в UI
pub fn render(self: Canvas, rect: dvui.Rect.Physical) !void {
    if (self.texture) |texture| {
        try dvui.renderTexture(texture, .{ .r = rect }, .{});
    }
}
