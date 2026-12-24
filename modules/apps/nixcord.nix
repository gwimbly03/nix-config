{
  programs.nixcord = {
    enable = true;

    discord = {
      electron.enable = false;
      phoenix = {
        enable = true;
        clientMod = "sunbird";
      };
    };

    vesktop.enable = false;

    config.plugins.sunbird = {
      read-all.enable = true;
      hide-media.enable = true;
      fakenitro.enable = true;
      better-folders = {
        enable = true;
        closeAllFolders = true;
        sidebar = true;
      };
    };
  };
}
