const std = @import("std");
const gio = @import("gio");
const gtk = @import("gtk");

const utils = @import("../utils.zig");

// Struct for Flatpak row
pub const FlatpakData = struct {
    settings: *gio.Settings,
};

// --- Flatpak Row Builder ---
pub fn buildFlatpakRow(list: *gtk.ListBox, settings: *gio.Settings) void {
    var row = gtk.ListBoxRow.new();
    const box = gtk.Box.new(.horizontal, 10);
    utils.applyRowLayout(row, box);

    var label = gtk.Label.new("Flatpak Permissions");
    gtk.Widget.setHalign(label.as(gtk.Widget), .start);
    gtk.Widget.setHexpand(label.as(gtk.Widget), @intFromBool(true));
    gtk.Box.append(box, label.as(gtk.Widget));

    var button = gtk.Button.newWithLabel("Sync Settings");
    gtk.Widget.setValign(button.as(gtk.Widget), .center);
    gtk.Widget.addCssClass(button.as(gtk.Widget), "suggested-action");
    gtk.Box.append(box, button.as(gtk.Widget));

    const data = std.heap.c_allocator.create(FlatpakData) catch unreachable;
    data.settings = settings; // In a real app we would ref this

    _ = gtk.Button.signals.clicked.connect(button.as(gtk.Button), ?*anyopaque, &onSyncFlatpak, data, .{});
    gtk.ListBox.append(list, row.as(gtk.Widget));
}

// --- Logic for Flatpak ---
fn onSyncFlatpak(_: *gtk.Button, data: ?*anyopaque) callconv(.c) void {
    const flatpak_data: *FlatpakData = @ptrCast(@alignCast(data));

    // Get current settings
    const gtk_theme_c = gio.Settings.getString(flatpak_data.settings, "gtk-theme");
    const icon_theme_c = gio.Settings.getString(flatpak_data.settings, "icon-theme");
    const gtk_theme = std.mem.span(gtk_theme_c);
    const icon_theme = std.mem.span(icon_theme_c);

    std.debug.print("Syncing Flatpak: GTK={s}, ICON={s}\n", .{ gtk_theme, icon_theme });

    // Construct Env args
    var buf_gtk: [256]u8 = undefined;
    const env_gtk = std.fmt.bufPrint(&buf_gtk, "GTK_THEME={s}", .{gtk_theme}) catch return;

    var buf_icon: [256]u8 = undefined;
    const env_icon = std.fmt.bufPrint(&buf_icon, "ICON_THEME={s}", .{icon_theme}) catch return;

    // Arguments for "flatpak override --user"
    const args = &[_][]const u8{
        "flatpak",                         "override",                        "--user",
        "--filesystem=xdg-config/gtk-4.0", "--filesystem=xdg-config/gtk-3.0",
        "--filesystem=xdg-config/Kvantum:ro", // Added Kvantum support
        "--filesystem=~/.icons",
        "--filesystem=~/.themes",
        "--filesystem=/usr/share/icons:ro",
        "--filesystem=/usr/share/themes:ro",
        "--env",
        env_gtk,
        "--env",
        env_icon,
    };

    var child = std.process.Child.init(args, std.heap.c_allocator);

    // Run command
    const term = child.spawnAndWait() catch |err| {
        std.debug.print("Failed to spawn flatpak: {}\n", .{err});
        return;
    };

    if (term == .Exited and term.Exited == 0) {
        std.debug.print("Flatpak override successful!\n", .{});
    } else {
        std.debug.print("Flatpak override failed or returned non-zero\n", .{});
    }
}
