const std = @import("std");
const gobject = @import("gobject");
const gio = @import("gio");
const gtk = @import("gtk");

const utils = @import("../utils.zig");

// Struct for Kvantum row
pub const KvantumData = struct {
    model: *gtk.StringList,
};

// --- Kvantum Row Builder ---
pub fn buildKvantumRow(list: *gtk.ListBox, label_text: [:0]const u8) void {
    var row = gtk.ListBoxRow.new();
    const box = gtk.Box.new(.horizontal, 10);
    utils.applyRowLayout(row, box);

    var label = gtk.Label.new(label_text);
    gtk.Widget.setHalign(label.as(gtk.Widget), .start);
    gtk.Widget.setHexpand(label.as(gtk.Widget), @intFromBool(true));
    gtk.Box.append(box, label.as(gtk.Widget));

    const string_list = gtk.StringList.new(null);

    // Scan standard Kvantum locations
    utils.scanDirectory(string_list, "/usr/share/Kvantum", null);
    if (utils.getHomePath(".config/Kvantum")) |p| utils.scanDirectory(string_list, p, null);

    var dropdown = gtk.DropDown.new(string_list.as(gio.ListModel), null);
    gtk.Widget.setValign(dropdown.as(gtk.Widget), .center);
    gtk.Box.append(box, dropdown.as(gtk.Widget));

    // Detect Current
    var config_buf: [256]u8 = undefined;
    const current = detectKvantumTheme(&config_buf) orelse "";

    var found_idx: u32 = 0;
    var i: u32 = 0;
    while (true) : (i += 1) {
        if (gtk.StringList.getString(string_list, i)) |item_c| {
            if (std.mem.eql(u8, std.mem.span(item_c), current)) {
                found_idx = i;
                break;
            }
        } else break;
    }
    gtk.DropDown.setSelected(dropdown, found_idx);

    const data = std.heap.c_allocator.create(KvantumData) catch unreachable;
    data.model = string_list;

    _ = gobject.Object.signals.notify.connect(dropdown.as(gobject.Object), ?*anyopaque, &onKvantumChanged, data, .{});
    gtk.ListBox.append(list, row.as(gtk.Widget));
}

// --- Logic for Kvantum ---
fn onKvantumChanged(obj: *gobject.Object, _: *gobject.ParamSpec, data: ?*anyopaque) callconv(.c) void {
    const dropdown = @as(*gtk.DropDown, @ptrCast(obj));
    const row_data: *KvantumData = @ptrCast(@alignCast(data));
    const idx = gtk.DropDown.getSelected(dropdown);
    const theme_name_c = gtk.StringList.getString(row_data.model, idx).?;
    const theme_name = std.mem.span(theme_name_c);

    std.debug.print("Kvantum Change: {s}\n", .{theme_name});
    applyKvantumTheme(theme_name) catch |err| {
        std.debug.print("Error applying Kvantum theme: {}\n", .{err});
    };
}

fn detectKvantumTheme(out_buffer: []u8) ?[]const u8 {
    const home_env = std.c.getenv("HOME") orelse return null;
    const home = std.mem.span(home_env);

    var path_buf: [1024]u8 = undefined;
    const config_path = std.fmt.bufPrint(&path_buf, "{s}/.config/Kvantum/kvantum.kvconfig", .{home}) catch return null;

    const file = std.fs.cwd().openFile(config_path, .{}) catch return null;
    defer file.close();

    // Fix: Read entire file to memory instead of using Reader interface
    const content = file.readToEndAlloc(std.heap.c_allocator, 1024 * 64) catch return null;
    defer std.heap.c_allocator.free(content);

    var it = std.mem.splitScalar(u8, content, '\n');
    while (it.next()) |line| {
        const trimmed = std.mem.trim(u8, line, " \r\t");
        if (std.mem.startsWith(u8, trimmed, "theme=")) {
            const value = trimmed[6..];
            // Copy found theme into the output buffer provided by caller
            if (value.len > out_buffer.len) return null;
            @memcpy(out_buffer[0..value.len], value);
            return out_buffer[0..value.len];
        }
    }
    return null;
}

fn applyKvantumTheme(theme: []const u8) !void {
    const home_env = std.c.getenv("HOME") orelse return error.NoHome;
    const home = std.mem.span(home_env);

    var path_buf: [1024]u8 = undefined;
    const config_path = try std.fmt.bufPrint(&path_buf, "{s}/.config/Kvantum/kvantum.kvconfig", .{home});

    // Read entire file into memory to modify it
    const file = std.fs.cwd().openFile(config_path, .{ .mode = .read_write }) catch |err| {
        if (err == error.FileNotFound) {
            if (std.fs.path.dirname(config_path)) |dir| {
                try std.fs.cwd().makePath(dir);
            }
            var new_file = try std.fs.cwd().createFile(config_path, .{});
            defer new_file.close();

            // Fix: Use direct file.writeAll instead of writer interface
            try new_file.writeAll("[General]\n");
            try new_file.writeAll("theme=");
            try new_file.writeAll(theme);
            try new_file.writeAll("\n");
            return;
        }
        return err;
    };
    defer file.close();

    const content = try file.readToEndAlloc(std.heap.c_allocator, 1024 * 1024);
    defer std.heap.c_allocator.free(content);

    try file.seekTo(0);
    try file.setEndPos(0);

    var found_general = false;
    var found_theme = false;

    var it = std.mem.splitScalar(u8, content, '\n');

    while (it.next()) |line| {
        const trimmed = std.mem.trim(u8, line, " \r");

        if (std.mem.eql(u8, trimmed, "[General]")) {
            found_general = true;
            try file.writeAll(line);
            try file.writeAll("\n");
            continue;
        }

        if (found_general and !found_theme and std.mem.startsWith(u8, trimmed, "theme=")) {
            try file.writeAll("theme=");
            try file.writeAll(theme);
            try file.writeAll("\n");
            found_theme = true;
        } else {
            if (line.len > 0) {
                try file.writeAll(line);
                try file.writeAll("\n");
            }
        }
    }

    if (!found_general) {
        try file.writeAll("\n[General]\n");
        try file.writeAll("theme=");
        try file.writeAll(theme);
        try file.writeAll("\n");
    } else if (!found_theme) {
        try file.writeAll("theme=");
        try file.writeAll(theme);
        try file.writeAll("\n");
    }
}
