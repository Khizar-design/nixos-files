{ lib, hostName, ... }:

# MangoHud for games launched with `mangohud %command%`. Hidden by default
# (Shift_R+F12 shows it); the frame cap applies either way. 275 sits just
# under the PC monitors' 280 Hz so VRR stays engaged.
lib.mkIf (hostName == "nixos-pc") {
  programs.mangohud = {
    enable = true;
    settings = {
      fps_limit = 275;
      no_display = true;
      toggle_hud = "Shift_R+F12";
      cpu_temp = true;
      cpu_power = true;
      gpu_temp = true;
      gpu_junction_temp = true;
      gpu_mem_temp = true;
      gpu_power = true;
      gpu_fan = true;
      vram = true;
      ram = true;
      frametime = true;
    };
  };
}
