const std = @import("std");
const Document = @import("../../models/Document.zig");
const pipeline = @import("pipeline.zig");
const DrawContext = pipeline.DrawContext;
const Color = @import("dvui").Color;

const Object = Document.Object;
const default_stroke: Color.PMA = .{ .r = 0, .g = 0, .b = 0, .a = 255 };
const default_thickness: f32 = 2.0;

/// Линия от (0,0) до end_point.
pub fn draw(ctx: *DrawContext, obj: *const Object) void {
    const ep_prop = obj.getProperty(.end_point) orelse return;
    const end_x = ep_prop.end_point.x;
    const end_y = ep_prop.end_point.y;
    const stroke = if (obj.getProperty(.stroke_rgba)) |s| pipeline.rgbaToPma(s.stroke_rgba) else default_stroke;
    const thickness = if (obj.getProperty(.thickness)) |t| t.thickness else default_thickness;
    drawLine(ctx, 0, 0, end_x, end_y, stroke, thickness);
}

/// Рисует отрезок по локальным концам (перевод в буфер внутри).
pub fn drawLine(ctx: *DrawContext, x0: f32, y0: f32, x1: f32, y1: f32, color: Color.PMA, thickness: f32) void {
    const w0 = ctx.localToWorld(x0, y0);
    const w1 = ctx.localToWorld(x1, y1);
    const b0 = ctx.worldToBuffer(w0.x, w0.y);
    const b1 = ctx.worldToBuffer(w1.x, w1.y);
    const t = &ctx.transform;
    const scale = @sqrt(t.scale.scale_x * ctx.scale_x * t.scale.scale_y * ctx.scale_y);
    const thickness_px: u32 = @max(@as(u32, 1), @as(u32, @intFromFloat(std.math.round(thickness * scale))));
    drawLineInBuffer(ctx, b0.x, b0.y, b1.x, b1.y, color, thickness_px);
}

/// Точка (px, py) лежит строго внутри круга с центром (cx, cy) и радиусом в квадрате r_sq (граница не включается).
fn insideCircle(px: i32, py: i32, cx: i32, cy: i32, r_sq: i32) bool {
    const dx = px - cx;
    const dy = py - cy;
    return dx * dx + dy * dy < r_sq;
}

/// Заливает круг в буфере (для скруглённых концов отрезка).
fn fillCircleAtBuffer(ctx: *DrawContext, cx: i32, cy: i32, radius: i32, color: Color.PMA) void {
    const bw: i32 = @intCast(ctx.buf_width);
    const bh: i32 = @intCast(ctx.buf_height);
    const r_sq = radius * radius;
    var dy: i32 = -radius;
    while (dy <= radius) : (dy += 1) {
        var dx: i32 = -radius;
        while (dx <= radius) : (dx += 1) {
            const px = cx + dx;
            const py = cy + dy;
            if (!insideCircle(px, py, cx, cy, r_sq)) continue;
            if (px >= 0 and px < bw and py >= 0 and py < bh) {
                ctx.blendPixelAtBuffer(@intCast(px), @intCast(py), color);
            }
        }
    }
}

fn drawLineInBuffer(ctx: *DrawContext, bx0: i32, by0: i32, bx1: i32, by1: i32, color: Color.PMA, thickness_px: u32) void {
    const bw = ctx.buf_width;
    const bh = ctx.buf_height;
    const dx: i32 = @intCast(@abs(bx1 - bx0));
    const dy: i32 = @intCast(@abs(by1 - by0));
    const sx: i32 = if (bx0 < bx1) 1 else -1;
    const sy: i32 = if (by0 < by1) 1 else -1;
    var err = dx - dy;
    var x = bx0;
    var y = by0;
    const half: i32 = @intCast(thickness_px / 2);
    const half_sq = half * half;
    const thickness_i: i32 = @intCast(thickness_px);

    // Брезенхем + штамп по доминирующей оси: горизонтальная линия — вертикальный штамп, вертикальная — горизонтальный.
    const more_horizontal = dx >= dy;

    while (true) {
        const near_start = @abs(x - bx0) + @abs(y - by0) <= thickness_i;
        const near_end = @abs(x - bx1) + @abs(y - by1) <= thickness_i;

        if (more_horizontal) {
            var yo: i32 = -half;
            while (yo <= half) : (yo += 1) {
                const py = y + yo;
                if (near_start and insideCircle(x, py, bx0, by0, half_sq)) continue;
                if (near_end and insideCircle(x, py, bx1, by1, half_sq)) continue;
                if (x >= 0 and x < @as(i32, @intCast(bw)) and py >= 0 and py < @as(i32, @intCast(bh))) {
                    ctx.blendPixelAtBuffer(@intCast(x), @intCast(py), color);
                }
            }
        } else {
            var xo: i32 = -half;
            while (xo <= half) : (xo += 1) {
                const px = x + xo;
                if (near_start and insideCircle(px, y, bx0, by0, half_sq)) continue;
                if (near_end and insideCircle(px, y, bx1, by1, half_sq)) continue;
                if (px >= 0 and px < @as(i32, @intCast(bw)) and y >= 0 and y < @as(i32, @intCast(bh))) {
                    ctx.blendPixelAtBuffer(@intCast(px), @intCast(y), color);
                }
            }
        }
        if (x == bx1 and y == by1) break;
        const e2 = 2 * err;
        if (e2 >= -dy) {
            err -= dy;
            x += sx;
        }
        if (e2 <= dx) {
            err += dx;
            y += sy;
        }
    }

    // Скруглённые концы: круги в крайних точках.
    if (half > 0) {
        fillCircleAtBuffer(ctx, bx0, by0, half, color);
        fillCircleAtBuffer(ctx, bx1, by1, half, color);
    }
}
