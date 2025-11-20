const std = @import("std");
const gobject = @import("gobject");
const gio = @import("gio");
const gtk = @import("gtk");

const utils = @import("../utils.zig");

// Struct for the Libadwaita row
pub const LibadwaitaData = struct {
    model: *gtk.StringList,
};

// --- Libadwaita/GTK4 Row Builder ---
pub fn buildLibadwaitaRow(list: *gtk.ListBox, label_text: [:0]const u8) void {
    var row = gtk.ListBoxRow.new();
    const box = gtk.Box.new(.horizontal, 10);
    utils.applyRowLayout(row, box);

    var label = gtk.Label.new(label_text);
    gtk.Widget.setHalign(label.as(gtk.Widget), .start);
    gtk.Widget.setHexpand(label.as(gtk.Widget), @intFromBool(true));
    gtk.Box.append(box, label.as(gtk.Widget));

    const string_list = gtk.StringList.new(null);
    // Default is "reset"
    gtk.StringList.append(string_list, "Default");

    if (utils.getHomePath(".themes")) |p| utils.scanDirectory(string_list, p, "gtk-4.0");
    if (utils.getHomePath(".local/share/themes")) |p| utils.scanDirectory(string_list, p, "gtk-4.0");

    var dropdown = gtk.DropDown.new(string_list.as(gio.ListModel), null);
    gtk.Widget.setValign(dropdown.as(gtk.Widget), .center);
    gtk.Box.append(box, dropdown.as(gtk.Widget));

    // --- Detect and Set Current ---
    var link_buf: [1024]u8 = undefined;
    const current_theme = detectLibadwaitaTheme(&link_buf) orelse "Default";

    var found_idx: u32 = 0;
    var i: u32 = 0;
    while (true) : (i += 1) {
        if (gtk.StringList.getString(string_list, i)) |item_c| {
            if (std.mem.eql(u8, std.mem.span(item_c), current_theme)) {
                found_idx = i;
                break;
            }
        } else break;
    }
    gtk.DropDown.setSelected(dropdown, found_idx);

    const data = std.heap.c_allocator.create(LibadwaitaData) catch unreachable;
    data.model = string_list;

    _ = gobject.Object.signals.notify.connect(dropdown.as(gobject.Object), ?*anyopaque, &onLibadwaitaChanged, data, .{});
    gtk.ListBox.append(list, row.as(gtk.Widget));
}

// --- Logic for Libadwaita (File System) ---
fn onLibadwaitaChanged(obj: *gobject.Object, _: *gobject.ParamSpec, data: ?*anyopaque) callconv(.c) void {
    const dropdown = @as(*gtk.DropDown, @ptrCast(obj));
    const row_data: *LibadwaitaData = @ptrCast(@alignCast(data));
    const idx = gtk.DropDown.getSelected(dropdown);
    const theme_name_c = gtk.StringList.getString(row_data.model, idx).?;
    const theme_name = std.mem.span(theme_name_c);

    std.debug.print("Libadwaita Change: {s}\n", .{theme_name});

    applyLibadwaitaTheme(theme_name) catch |err| {
        std.debug.print("Error applying theme: {}\n", .{err});
    };
}

fn applyLibadwaitaTheme(theme: []const u8) !void {
    const home_env = std.c.getenv("HOME") orelse return error.NoHome;
    const home = std.mem.span(home_env);

    // Paths
    var buf: [1024]u8 = undefined;
    const config_path = try std.fmt.bufPrint(&buf, "{s}/.config/gtk-4.0", .{home});

    // Reset (Delete existing symlinks/files)
    const cwd = std.fs.cwd();

    // Try to open config dir, make it if missing
    var config_dir = try cwd.makeOpenPath(config_path, .{});
    defer config_dir.close();

    // Delete gtk.css
    config_dir.deleteFile("gtk.css") catch {};
    // Delete gtk-dark.css
    config_dir.deleteFile("gtk-dark.css") catch {};
    // Delete assets folder (recursively)
    config_dir.deleteTree("assets") catch {};

    // If "Default", we are done (just reset)
    if (std.mem.eql(u8, theme, "Default")) return;

    // Install New Theme
    // Find where the theme is located (~/.themes or ~/.local/share/themes)
    var source_path_buf: [1024]u8 = undefined;
    var found_path: ?[]const u8 = null;

    // Check ~/.themes
    const path_a = try std.fmt.bufPrint(&source_path_buf, "{s}/.themes/{s}/gtk-4.0", .{ home, theme });
    if (cwd.access(path_a, .{}) catch null) |_| {
        found_path = path_a;
    } else {
        // Check ~/.local/share/themes
        const path_b = try std.fmt.bufPrint(&source_path_buf, "{s}/.local/share/themes/{s}/gtk-4.0", .{ home, theme });
        if (cwd.access(path_b, .{}) catch null) |_| {
            found_path = path_b;
        }
    }

    if (found_path) |src| {
        // Create Symlinks
        // Note: Symlinks usually need absolute paths for the target to resolve correctly
        // when linked from a different directory.

        // Link gtk.css
        var target_buf: [1024]u8 = undefined;
        const target_css = try std.fmt.bufPrint(&target_buf, "{s}/gtk.css", .{src});
        try config_dir.symLink(target_css, "gtk.css", .{});

        // Link gtk-dark.css
        const target_dark = try std.fmt.bufPrint(&target_buf, "{s}/gtk-dark.css", .{src});
        // Only link if source exists
        if (cwd.access(target_dark, .{}) catch null) |_| {
            try config_dir.symLink(target_dark, "gtk-dark.css", .{});
        }

        // Link assets
        const target_assets = try std.fmt.bufPrint(&target_buf, "{s}/assets", .{src});
        if (cwd.access(target_assets, .{}) catch null) |_| {
            try config_dir.symLink(target_assets, "assets", .{});
        }

        std.debug.print("Applied theme files from {s}\n", .{src});
    }
}

fn detectLibadwaitaTheme(out_buffer: []u8) ?[]const u8 {
    const home_env = std.c.getenv("HOME") orelse return null;
    const home = std.mem.span(home_env);

    var path_buf: [1024]u8 = undefined;
    // The file we are checking is ~/.config/gtk-4.0/gtk.css
    const link_path = std.fmt.bufPrint(&path_buf, "{s}/.config/gtk-4.0/gtk.css", .{home}) catch return null;

    // Read the symlink
    // It usually points to ".../themes/<ThemeName>/gtk-4.0/gtk.css"
    const target_path = std.fs.cwd().readLink(link_path, out_buffer) catch return null;

    // We want to extract <ThemeName>.
    // Strategy: Find "/gtk-4.0/" and assume the folder name immediately preceding it is the theme name.
    if (std.mem.indexOf(u8, target_path, "/gtk-4.0/")) |idx| {
        const parent_part = target_path[0..idx];
        const basename = std.fs.path.basename(parent_part);
        return basename;
    }

    return null;
}
