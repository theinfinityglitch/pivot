<h1 align="center">Pivot</h1>
<h4 align="center">A lightweight and hackable Wayland launcher</h4>

> **🚧 Warning:** Proceed at your own risk. This is an in-development project, which is another way of saying that it will change quite a lot. Expect a lot of breaking changes and things that are not stable yet.

**Pivot** is a lightweight focussed launcher for wayland (x11 not planned for now) desktops. On it's simplest form excluding the default plugins, it's just a layer shell client that handles input focus and a LuaJIT runtime.

Being fully customizable using CSS and custom plugins, this is a ultimate build your own launcher (not comparing to custom built launchers or something like that T-T). Also, I use to see it as a Swiss Army Knife due to it's nature of being extremely extensible and multi-use.

# Planned features

- Single binary that acts as the launcher and messenger
- Background runtime that manages the LuaJIT runtimes for the plugins
- Toggleable launcher window. Can be toggled to any plugin view
- Reactive interface system based on Lua
- Fully customizable interface look via CSS
- Lazy loading plugins

# Roadmap (0.1.0)

- [x] Project setup: Clear exit setup + basic app loop
- [x] Message handling via IPC
- [x] Make a binding for EGL
- [x] Open a basic layer shell client and clear it with OpenGL
- [x] Scan for the Lua config entry file (init.lua)
- [ ] Start a LuaJIT VM for the config
- [ ] Implement a interface framework
- [ ] Integrate the Lua API

# Building from source

To build from source, you need the wayland headers, wayland client, wayland egl and opengl packages of your system. Ofc, you also need the Zig tooling, especially the Zig 0.17.x compiler. Git is optional in case you download the project as a zip.

```bash
git clone https://github.com/theinfinityglitch/pivot.git
cd pivot
zig build
```

The first build might take time, and as Zig needs to fetch the dependecies, you will also need internet connection on the first build.

# Usage

- `pivot`: Starts the daemon/server.
- `pivot help`: Displays the help message. Pretty basic version yet
- `pivot msg`: Talks to the running daemon/server. Can be mixed with `toggle`, `show`, `hide`, `status` and `quit`.

The daemon will try to find the `init.lua` file when it starts, if you need to specify the file, you can do so with `pivot --config <path>` (`-c <path>` can also be used instead)
