const std = @import("std");
const gobject = @import("gobject");
const gio = @import("gio");
const gtk = @import("gtk");

const utils = @import("../utils.zig");

// Struct for GSettings rows
const RowData = struct {
    settings: *gio.Settings,
    key: [:0]const u8,
    model: *gtk.StringList,
};

pub const ScanType = enum { Icons, Themes };

// --- Standard GSettings Row Builder ---
pub fn buildRow(list: *gtk.ListBox, label_text: [:0]const u8, settings: *gio.Settings, key: [:0]const u8, scan_type: ScanType) void {
    var row = gtk.ListBoxRow.new();
    const box = gtk.Box.new(.horizontal, 10);
    utils.applyRowLayout(row, box);

    var label = gtk.Label.new(label_text);
    gtk.Widget.setHalign(label.as(gtk.Widget), .start);
    gtk.Widget.setHexpand(label.as(gtk.Widget), @intFromBool(true));
    gtk.Box.append(box, label.as(gtk.Widget));

    // Populate Model
    const string_list = gtk.StringList.new(null);

    if (scan_type == .Icons) {
        utils.scanDirectory(string_list, "/usr/share/icons", null);
        if (utils.getHomePath(".local/share/icons")) |p| utils.scanDirectory(string_list, p, null);
    } else {
        utils.scanDirectory(string_list, "/usr/share/themes", null);
        if (utils.getHomePath(".local/share/themes")) |p| utils.scanDirectory(string_list, p, null);
        if (utils.getHomePath(".themes")) |p| utils.scanDirectory(string_list, p, null);
    }

    // Ensure current is in list
    const current_gchar = gio.Settings.getString(settings, key);
    gtk.StringList.append(string_list, current_gchar);

    var dropdown = gtk.DropDown.new(string_list.as(gio.ListModel), null);
    gtk.Widget.setValign(dropdown.as(gtk.Widget), .center);
    gtk.Box.append(box, dropdown.as(gtk.Widget));

    // Select current
    const current_slice = std.mem.span(current_gchar);
    var found_idx: u32 = 0;
    var i: u32 = 0;
    while (true) : (i += 1) {
        if (gtk.StringList.getString(string_list, i)) |item_c| {
            if (std.mem.eql(u8, std.mem.span(item_c), current_slice)) {
                found_idx = i;
                break;
            }
        } else break;
    }
    gtk.DropDown.setSelected(dropdown, found_idx);

    // Connect
    const row_data = std.heap.c_allocator.create(RowData) catch unreachable;
    row_data.settings = settings;
    row_data.key = key;
    row_data.model = string_list;

    _ = gobject.Object.signals.notify.connect(dropdown.as(gobject.Object), ?*anyopaque, &onSelectionChanged, row_data, .{});
    gtk.ListBox.append(list, row.as(gtk.Widget));
}

// --- Logic for GSettings ---
fn onSelectionChanged(obj: *gobject.Object, _: *gobject.ParamSpec, data: ?*anyopaque) callconv(.c) void {
    const dropdown = @as(*gtk.DropDown, @ptrCast(obj));
    const row_data: *RowData = @ptrCast(@alignCast(data));
    const idx = gtk.DropDown.getSelected(dropdown);
    const item = gtk.StringList.getString(row_data.model, idx).?;

    std.debug.print("GSetting {s}: {s}\n", .{ row_data.key, item });
    _ = gio.Settings.setString(row_data.settings, row_data.key, item);
}
