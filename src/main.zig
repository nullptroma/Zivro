const std = @import("std");
const builtin = @import("builtin");
const dvui = @import("dvui");
const dvui_ext = @import("ui/dvui_ext.zig");
const SDLBackend = @import("sdl-backend");
const ImageRect = @import("models/basic_models.zig").ImageRect;
const WindowContext = @import("WindowContext.zig");
const sdl_c = SDLBackend.c;
const Allocator = std.mem.Allocator;
const Color = dvui.Color;

pub fn main() !void {
    var gpa = std.heap.GeneralPurposeAllocator(.{}){};
    const allocator = gpa.allocator();

    var backend = try SDLBackend.initWindow(.{
        .allocator = allocator,
        .size = .{ .w = 800.0, .h = 600.0 },
        .title = "My DVUI App",
        .vsync = true,
    });
    defer backend.deinit();

    var win = try dvui.Window.init(@src(), allocator, backend.backend(), .{
        .theme = switch (backend.preferredColorScheme() orelse .light) {
            .light => dvui.Theme.builtin.adwaita_light,
            .dark => dvui.Theme.builtin.adwaita_dark,
        },
    });
    defer win.deinit();

    var ctx = try WindowContext.init(allocator);
    defer ctx.deinit();

    var interrupted = false;
    main_loop: while (true) {
        // beginWait coordinates with waitTime below to run frames only when needed
        const nstime = win.beginWait(interrupted);

        // marks the beginning of a frame for dvui, can call dvui functions after this
        try win.begin(nstime);

        // send all SDL events to dvui for processing
        try backend.addAllEvents(&win);

        // if dvui widgets might not cover the whole window, then need to clear
        // the previous frame's render
        _ = SDLBackend.c.SDL_SetRenderDrawColor(backend.renderer, 0, 0, 0, 255);
        _ = SDLBackend.c.SDL_RenderClear(backend.renderer);

        const keep_running = gui_frame(&ctx);
        if (!keep_running) break :main_loop;

        // marks end of dvui frame, don't call dvui functions after this
        // - sends all dvui stuff to backend for rendering, must be called before renderPresent()
        const end_micros = try win.end(.{});

        // cursor management
        try backend.setCursor(win.cursorRequested());
        try backend.textInputRect(win.textInputRequested());

        // render frame to OS
        try backend.renderPresent();

        // waitTime and beginWait combine to achieve variable framerates
        const wait_event_micros = win.waitTime(end_micros);
        interrupted = try backend.waitEventTimeout(wait_event_micros);
    }
}

fn gui_frame(ctx: *WindowContext) bool {
    const ctrl: bool = dvui.currentWindow().modifiers.control();
    const active_doc = ctx.activeDocument();

    for (dvui.events()) |*e| {
        if (e.evt == .window and e.evt.window.action == .close) return false;
        if (e.evt == .app and e.evt.app.action == .quit) return false;
    }

    const root = dvui.box(
        @src(),
        .{ .dir = .vertical },
        .{ .expand = .both, .background = true, .style = .window },
    );
    defer root.deinit();

    // Верхняя строка: таббар (вкладки документов + кнопка "Новый")
    var tab_bar = dvui.box(@src(), .{ .dir = .horizontal }, .{ .expand = .horizontal, .min_size_content = .{ .h = 32 }, .background = true, .padding = dvui.Rect.all(4) });
    {
        for (ctx.documents.items, 0..) |open_doc, i| {
            _ = open_doc;
            var buf: [32]u8 = undefined;
            const label = std.fmt.bufPrint(&buf, "Doc {d}", .{i + 1}) catch "Doc";
            if (dvui.button(@src(), label, .{}, .{ .id_extra = i })) {
                ctx.setActiveDocument(i);
            }
        }
        if (dvui.button(@src(), "+", .{}, .{})) {
            ctx.addNewDocument() catch |err| {
                std.debug.print("addNewDocument error: {}\n", .{err});
            };
        }
    }
    tab_bar.deinit();

    // Нижняя строка: левая панель + контент
    var content_row = dvui.box(@src(), .{ .dir = .horizontal }, .{ .expand = .both }); // no background to not override
    {
        // Левая панель с фиксированной шириной (инструменты для активного документа)
        var left_panel = dvui.box(@src(), .{ .dir = .vertical }, .{ .expand = .vertical, .min_size_content = .{ .w = 200 }, .background = true });
        {
            dvui.label(@src(), "Tools", .{}, .{});
            if (active_doc) |doc| {
                const canvas = &doc.canvas;
                if (dvui.button(@src(), "Fill Random Color", .{}, .{}) or ctx.frame_index == 0) {
                    canvas.exampleReset() catch |err| {
                        std.debug.print("Error reset example: {}\n", .{err});
                    };
                    canvas.pos = .{ .x = 400, .y = 400 };
                }
                if (dvui.checkbox(@src(), &canvas.native_scaling, "Scaling", .{})) {}
                if (dvui.button(@src(), if (doc.cpu_render.type == .Gradient) "Gradient" else "Squares", .{}, .{})) {
                    if (doc.cpu_render.type == .Gradient) {
                        doc.cpu_render.type = .Squares;
                    } else {
                        doc.cpu_render.type = .Gradient;
                    }
                    canvas.redrawExample() catch {};
                }
            } else {
                dvui.label(@src(), "No document", .{}, .{});
            }
        }
        left_panel.deinit();

        // Правая панель — контент выбранного документа или заглушка
        const back = dvui.box(
            @src(),
            .{ .dir = .horizontal },
            .{ .expand = .both, .padding = dvui.Rect.all(12), .background = true },
        );
        {
            const fill_color = Color.black.opacity(0.25);
            var right_panel = dvui.box(
                @src(),
                .{ .dir = .vertical },
                .{
                    .expand = .both,
                    .background = true,
                    .padding = dvui.Rect.all(5),
                    .corner_radius = dvui.Rect.all(24),
                    .color_fill = fill_color,
                },
            );
            {
                if (active_doc) |doc| {
                    const canvas = &doc.canvas;
                    var textured = dvui_ext.texturedBox(right_panel.data().contentRectScale(), dvui.Rect.all(20));
                    {
                        var overlay = dvui.overlay(
                            @src(),
                            .{ .expand = .both },
                        );
                        {
                            var scroll = dvui.scrollArea(
                                @src(),
                                .{
                                    .scroll_info = &canvas.scroll,
                                    .vertical_bar = .auto,
                                    .horizontal_bar = .auto,
                                },
                                .{
                                    .expand = .both,
                                    .background = false,
                                },
                            );
                            {
                                const natural_scale = if (canvas.native_scaling) 1 else dvui.windowNaturalScale();
                                const img_size = canvas.getScaledImageSize();

                                const viewport_rect = scroll.data().contentRect();
                                const scroll_current = dvui.Point{ .x = canvas.scroll.viewport.x, .y = canvas.scroll.viewport.y };

                                const viewport_px = dvui.Rect{
                                    .x = viewport_rect.x * natural_scale,
                                    .y = viewport_rect.y * natural_scale,
                                    .w = viewport_rect.w * natural_scale,
                                    .h = viewport_rect.h * natural_scale,
                                };
                                const scroll_px = dvui.Point{
                                    .x = scroll_current.x * natural_scale,
                                    .y = scroll_current.y * natural_scale,
                                };

                                canvas.updateVisibleImageRect(viewport_px, scroll_px) catch |err| {
                                    std.debug.print("updateVisibleImageRect error: {}\n", .{err});
                                };

                                const content_w_px: u32 = img_size.x + img_size.w;
                                const content_h_px: u32 = img_size.y + img_size.h;
                                const content_w = @as(f32, @floatFromInt(content_w_px)) / natural_scale;
                                const content_h = @as(f32, @floatFromInt(content_h_px)) / natural_scale;

                                var canvas_layer = dvui.overlay(
                                    @src(),
                                    .{ .min_size_content = .{ .w = content_w, .h = content_h }, .background = false },
                                );
                                {
                                    if (canvas.texture) |tex| {
                                        const vis = canvas._visible_rect orelse ImageRect{ .x = 0, .y = 0, .w = 0, .h = 0 };
                                        const left = @as(f32, @floatFromInt(img_size.x + vis.x)) / natural_scale;
                                        const top = @as(f32, @floatFromInt(img_size.y + vis.y)) / natural_scale;

                                        _ = dvui.image(
                                            @src(),
                                            .{ .source = .{ .texture = tex } },
                                            .{
                                                .background = false,
                                                .expand = .none,
                                                .gravity_x = 0.0,
                                                .gravity_y = 0.0,
                                                .margin = .{ .x = left, .y = top, .w = canvas.pos.x, .h = canvas.pos.y },
                                                .min_size_content = .{
                                                    .w = @as(f32, @floatFromInt(vis.w)) / natural_scale,
                                                    .h = @as(f32, @floatFromInt(vis.h)) / natural_scale,
                                                },
                                                .max_size_content = .{
                                                    .w = @as(f32, @floatFromInt(vis.w)) / natural_scale,
                                                    .h = @as(f32, @floatFromInt(vis.h)) / natural_scale,
                                                },
                                            },
                                        );
                                    }
                                }
                                canvas_layer.deinit();

                                if (ctrl) {
                                    for (dvui.events()) |*e| {
                                        switch (e.evt) {
                                            .mouse => |mouse| {
                                                const action = mouse.action;
                                                if (dvui.eventMatchSimple(e, scroll.data()) and (action == .wheel_x or action == .wheel_y)) {
                                                    switch (action) {
                                                        .wheel_y => |y| {
                                                            canvas.addZoom(y / 1000);
                                                            canvas.redrawExample() catch {};
                                                        },
                                                        else => {},
                                                    }
                                                    e.handled = true;
                                                }
                                            },
                                            else => {},
                                        }
                                    }
                                }
                            }
                            scroll.deinit();

                            dvui.label(@src(), "Canvas", .{}, .{ .gravity_x = 0.5, .gravity_y = 0.0 });
                        }
                        overlay.deinit();
                    }
                    textured.deinit();
                } else {
                    var no_doc_center = dvui.box(
                        @src(),
                        .{ .dir = .vertical },
                        .{ .expand = .both, .padding = dvui.Rect.all(20) },
                    );
                    {
                        dvui.label(@src(), "No document open", .{}, .{});
                        if (dvui.button(@src(), "New document", .{}, .{})) {
                            ctx.addNewDocument() catch |err| {
                                std.debug.print("addNewDocument error: {}\n", .{err});
                            };
                        }
                    }
                    no_doc_center.deinit();
                }
            }
            right_panel.deinit();
        }
        back.deinit();
    }
    content_row.deinit();

    ctx.frame_index += 1;

    return true;
}
