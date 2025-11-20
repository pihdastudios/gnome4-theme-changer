const std = @import("std");
const gtk = @import("gtk");

// --- Helpers ---

/// Adds a GTK Box as a child of GTK ListBoxRow
///
/// Arguments:
/// - row: The GTK ListBoxRow to populate.
/// - box: The GTK Box to attach.
pub fn applyRowLayout(row: *gtk.ListBoxRow, box: *gtk.Box) void {
    gtk.Widget.setMarginTop(box.as(gtk.Widget), 10);
    gtk.Widget.setMarginBottom(box.as(gtk.Widget), 10);
    gtk.Widget.setMarginStart(box.as(gtk.Widget), 10);
    gtk.Widget.setMarginEnd(box.as(gtk.Widget), 10);
    gtk.ListBoxRow.setChild(row, box.as(gtk.Widget));
}

/// Gets the full home path.
///
/// Arguments:
/// - subpath: The subpath to get the full path.
///
/// Returns:
/// - The full path to the subpath.
pub fn getHomePath(subpath: []const u8) ?[]const u8 {
    if (std.c.getenv("HOME")) |home_ptr| {
        const home = std.mem.span(home_ptr);
        const full = std.fs.path.join(std.heap.c_allocator, &[_][]const u8{ home, subpath }) catch return null;
        return full;
    }
    return null;
}

/// Scans a directory and appends folder names to the model.
///
/// Arguments:
/// - model: The GTK StringList to populate.
/// - path: The absolute path to scan (e.g., "/usr/share/themes").
/// - required_subpath: Optional. If set (e.g., "gtk-4.0"), a folder is only
///   added if it contains this subfolder. Pass `null` for standard scanning.
pub fn scanDirectory(model: *gtk.StringList, path: []const u8, required_subpath: ?[]const u8) void {
    var dir = std.fs.cwd().openDir(path, .{ .iterate = true }) catch return;
    defer dir.close();

    var it = dir.iterate();
    while (it.next() catch null) |entry| {
        if (entry.kind == .directory) {

            // Check for specific subfolder (e.g. 'gtk-4.0')
            if (required_subpath) |sub| {
                var check_buf: [1024]u8 = undefined;
                // Construct path: /path/theme_name/required_subpath
                const full_check_path = std.fmt.bufPrint(&check_buf, "{s}/{s}/{s}", .{ path, entry.name, sub }) catch continue;

                // If access fails (file doesn't exist), skip this entry
                std.fs.cwd().access(full_check_path, .{}) catch continue;
            }

            // Add to Model
            var name_buf: [256]u8 = undefined;
            // GTK requires null-terminated strings (Z)
            const name = std.fmt.bufPrintZ(&name_buf, "{s}", .{entry.name}) catch continue;
            gtk.StringList.append(model, name.ptr);
        }
    }
}
