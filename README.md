# **Gnome4 Theme Changer**

A native, comprehensive GNOME 4 theme changer written in **Zig**.  
This application mimics the appearance functionality of GNOME Tweaks but adds specific power-user features like managing **Libadwaita** (GTK4) themes via gtk.css injection, modifying **Kvantum** (Qt) configurations, and syncing permissions/themes to **Flatpak** applications.
![screenshot](img/image.png?raw=true)

## **Features**

* **GTK & Icon Management**: Change Legacy Applications (GTK3), Cursor, and Icon themes.  
* **Shell Integration**: Change GNOME Shell themes (requires User Themes extension).  
* **Libadwaita Theming**: Force specific themes on GTK4/Libadwaita apps by managing \~/.config/gtk-4.0 symlinks.  
* **Kvantum Support**: Detect and apply Kvantum themes for Qt applications.  
* **Flatpak Sync**: One-click synchronization of your current GTK/Icon themes to Flatpak, including automatic permission granting for filesystem access.

## **Prerequisites**

To build and run this project, you need the following installed on your system:

### **1\. Zig Compiler**

* **Version**: 0.15.2 (or newer)  
* Download from [ziglang.org](https://ziglang.org/download/)

### **2\. System Dependencies**

This application relies on GObject Introspection and GTK4 libraries.  
**Debian / Ubuntu / Pop\!\_OS:**
```
sudo apt update  
sudo apt install libgtk-4-dev build-essential
```

**Fedora:**  
```
sudo dnf install gtk4-devel
```

**Arch Linux:**
```
sudo pacman \-S gtk4 base-devel
```

## **Build & Run**

Once dependencies are installed, navigate to the project directory and run:  
```
zig build run
```

This command will compile the application and launch it immediately.

## **Dependency Configuration**

This project uses the **Zig Build System**. The bindings are configured via build.zig to link against system libraries:

* **glib** (glib2)  
* **gobject** (gobject2)  
* **gio** (gio2)  
* **gtk** (gtk4)  
* **gdk** (gdk4)

If you encounter linking errors, ensure your PKG\_CONFIG\_PATH is set correctly, though standard installations should work out of the box.

## **Troubleshooting**

"No themes found in Libadwaita dropdown"  
Ensure you have themes installed in \~/.themes or \~/.local/share/themes. The folder structure inside the theme must contain a gtk-4.0 subdirectory to be detected as a valid Libadwaita override.  
"Flatpak Sync Failed"  
Ensure you have flatpak installed and that you are running the application as your user (not root), as it modifies user-space overrides.

## **License**

MPL-2.0

## **References**
* libadwaita-theme-changer https://github.com/odziom91/libadwaita-theme-changer
* zgtk-gobject https://github.com/bgub/zig-gtk4-starter/tree/zig-gobject
* ...and Gemini for doc diving.


## **TODO**
* Localization
* Recheck needed dependencies.
* System flatpak permission support.
* CI/CD
* Tests