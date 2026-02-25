//! Список инструментов по умолчанию для тулбара. Реализации — в каталоге tools/.

const Toolbar = @import("Toolbar.zig");
const line = @import("tools/line.zig");
const icons = @import("icons.zig");

pub const default_tools = [_]Toolbar.ToolDescriptor{
    .{
        .name = "Line",
        .icon_tvg = icons.line,
        .implementation = &line.tool,
    },
};
