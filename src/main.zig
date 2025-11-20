const std = @import("std");
const gio = @import("gio");
const gtk = @import("gtk");

const utils = @import("utils.zig");
const kv = @import("features/kvantum.zig");
const fp = @import("features/flatpak.zig");
const adw = @import("features/libadwaita.zig");
const gs = @import("features/gsettings.zig");

pub fn main() void {
    var app = gtk.Application.new("com.example.zigtweaks", .{});
    defer app.unref();

    _ = gio.Application.signals.activate.connect(app, ?*anyopaque, &activate, null, .{});

    const status = gio.Application.run(
        app.as(gio.Application),
        @intCast(std.os.argv.len),
        std.os.argv.ptr,
    );
    std.process.exit(@intCast(status));
}

fn activate(app: *gtk.Application, _: ?*anyopaque) callconv(.c) void {
    var window = gtk.ApplicationWindow.new(app);
    gtk.Window.setTitle(window.as(gtk.Window), "Theme Changer");
    gtk.Window.setDefaultSize(window.as(gtk.Window), 500, 650); // Increased height

    // --- Main Layout ---
    var clamp = gtk.Box.new(.vertical, 0);
    gtk.Widget.setHalign(clamp.as(gtk.Widget), .center);
    gtk.Widget.setSizeRequest(clamp.as(gtk.Widget), 450, -1);
    gtk.Window.setChild(window.as(gtk.Window), clamp.as(gtk.Widget));

    var list_box = gtk.ListBox.new();
    gtk.Widget.setMarginTop(list_box.as(gtk.Widget), 30);
    gtk.Widget.addCssClass(list_box.as(gtk.Widget), "boxed-list");
    gtk.ListBox.setSelectionMode(list_box, .none);
    gtk.Box.append(clamp, list_box.as(gtk.Widget));

    // --- GSettings Setup ---
    const desktop_settings = gio.Settings.new("org.gnome.desktop.interface");

    // --- Standard Rows ---
    gs.buildRow(list_box, "Cursor", desktop_settings, "cursor-theme", .Icons);
    gs.buildRow(list_box, "Icons", desktop_settings, "icon-theme", .Icons);
    gs.buildRow(list_box, "Legacy Applications", desktop_settings, "gtk-theme", .Themes);

    // --- Libadwaita (GTK 4.0) Row ---
    adw.buildLibadwaitaRow(list_box, "Libadwaita Theme");

    // --- Kvantum (Qt) Row ---
    kv.buildKvantumRow(list_box, "Kvantum Theme");

    // --- Shell Theme ---
    const source = gio.SettingsSchemaSource.getDefault().?;
    const shell_schema_id = "org.gnome.shell.extensions.user-theme";

    if (gio.SettingsSchemaSource.lookup(source, shell_schema_id, @intFromBool(true)) != null) {
        const shell_settings = gio.Settings.new(shell_schema_id);
        gs.buildRow(list_box, "Shell", shell_settings, "name", .Themes);
    }

    // --- Flatpak Integration ---
    fp.buildFlatpakRow(list_box, desktop_settings);

    gtk.Widget.show(window.as(gtk.Widget));
}
