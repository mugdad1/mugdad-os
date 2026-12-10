{
  config,
  variables,
  ...
}: {
  home.sessionVariables = {
    # XDG_CURRENT_DESKTOP / XDG_SESSION_TYPE / XDG_SESSION_DESKTOP are NOT set
    # here: these variables are shared by every session, so a hard-coded
    # desktop name would leak into the wrong one. The greetd session wrappers
    # (modules/desktop/services.nix) export the right values for whichever
    # session was picked at login.

    # XKB_* is a fallback for anything that reads the environment; Hyprland
    # sets the layout explicitly (modules/home/desktop/hyprland/settings.nix)
    # and Cinnamon keeps its own keyboard settings.
    XKB_DEFAULT_LAYOUT = variables.keyboardLayout;
    XKB_DEFAULT_OPTIONS = variables.keyboardOptions;

    # Wayland-only toolkit hints are NOT set here: sessionVariables end up in
    # environment.d, which the systemd user manager imports for every session,
    # so they would leak into an X11 login and leave GTK/Qt/Electron apps
    # looking for a Wayland socket that does not exist. The Wayland session
    # wrapper (modules/desktop/sessions.nix) exports them for the sessions that
    # actually need them.
    DIRENV_LOG_FORMAT = "";
    QT_WAYLAND_DISABLE_WINDOWDECORATION = 1;

    NH_FLAKE = "${config.home.homeDirectory}/mugdad-os";

    WINEDLLOVERRIDES = "winemenubuilder.exe=d";
  };
}
