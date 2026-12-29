# What a sync must not change unseen on the evaluated host: how it boots and is
# reached, who may log in, whose identity and approval it uses, what it trusts,
# and what its agents are told they may do.
# Secrets appear as declarations, never values: evaluating decrypts nothing.
# An option upstream renames breaks this file: point it at the new name.
c:
let
  inherit (builtins) mapAttrs attrNames;
  keep = wanted: set: removeAttrs set (builtins.filter (n: !wanted n) (attrNames set));
  sub = names: keep (n: builtins.elem n names);
  # The name of a file in the store, without the hash each commit changes.
  fileName =
    path: builtins.elemAt (builtins.match "([a-z0-9]{32}-)?(.*)" (baseNameOf (toString path))) 1;
  # The text of a home file, whichever way it was declared.
  textOf =
    f:
    if f.text != null then
      f.text
    else if f.source ? text then
      f.source.text
    else
      builtins.readFile f.source;
in
{
  hostName = c.networking.hostName;
  fileSystems = mapAttrs (
    _: f: sub [ "device" "fsType" "options" "label" "neededForBoot" "autoFormat" ] f
  ) c.fileSystems;
  swapDevices = map (sub [
    "device"
    "size"
  ]) c.swapDevices;
  zram = sub [ "enable" "algorithm" "memoryPercent" ] c.zramSwap;
  loader = {
    systemd-boot = {
      inherit (c.boot.loader.systemd-boot) enable configurationLimit editor;
      memtest86 = c.boot.loader.systemd-boot.memtest86.enable;
    };
    grub = c.boot.loader.grub.enable;
    efi = { inherit (c.boot.loader.efi) canTouchEfiVariables efiSysMountPoint; };
    timeout = c.boot.loader.timeout;
  };
  initrdModules = c.boot.initrd.availableKernelModules;
  initrdKernelModules = c.boot.initrd.kernelModules;
  kernelModules = c.boot.kernelModules;
  blacklistedKernelModules = c.boot.blacklistedKernelModules;
  kernelParams = c.boot.kernelParams;
  kernel = c.boot.kernelPackages.kernel.version;
  logind = c.services.logind.settings;
  sleep = c.systemd.sleep.settings;
  networkmanager = {
    inherit (c.networking.networkmanager) enable dns;
    inherit (c.networking.networkmanager.ensureProfiles) environmentFiles profiles;
  };
  nameservers = c.networking.nameservers;
  enableIPv6 = c.networking.enableIPv6;
  timeZone = c.time.timeZone;
  users = mapAttrs (_: u: {
    inherit (u)
      uid
      isNormalUser
      extraGroups
      linger
      description
      hashedPasswordFile
      ;
    keys = u.openssh.authorizedKeys.keys;
    keyFiles = map toString u.openssh.authorizedKeys.keyFiles;
  }) (keep (n: n == "root" || c.users.users.${n}.isNormalUser) c.users.users);
  allKeys = builtins.concatMap (n: c.users.users.${n}.openssh.authorizedKeys.keys) (
    attrNames c.users.users
  );
  sshd = {
    inherit (c.services.openssh)
      enable
      openFirewall
      ports
      settings
      authorizedKeysFiles
      authorizedKeysCommand
      authorizedKeysCommandUser
      extraConfig
      ;
  };
  sudo = { inherit (c.security.sudo) wheelNeedsPassword execWheelOnly extraRules; };
  polkit = c.security.polkit.extraConfig;
  tailscale = {
    inherit (c.services.tailscale)
      enable
      openFirewall
      extraUpFlags
      extraSetFlags
      authKeyFile
      ;
  };
  myUser = c.myConfig.user;
  adminKeys = c.myConfig.admin.authorizedKeys;
  factory = {
    inherit (c.myConfig.factory) repos size;
    deploy = sub [ "repo" "environment" ] c.myConfig.factory.deploy;
  };
  factoryOptions = attrNames c.myConfig.factory;
  nixSettings = c.nix.settings;
  nixExtraOptions = c.nix.extraOptions;
  secrets = mapAttrs (
    _: s:
    sub [ "owner" "mode" "path" "sopsFile" "neededForUsers" ] (s // { sopsFile = fileName s.sopsFile; })
  ) c.sops.secrets;
  sopsKeys = { inherit (c.sops.age) keyFile sshKeyPaths generateKey; };
  firewall = {
    inherit (c.networking.firewall)
      enable
      allowedTCPPorts
      allowedUDPPorts
      allowedTCPPortRanges
      allowedUDPPortRanges
      trustedInterfaces
      ;
    interfaces = mapAttrs (
      _: i: sub [ "allowedTCPPorts" "allowedUDPPorts" "allowedTCPPortRanges" "allowedUDPPortRanges" ] i
    ) c.networking.firewall.interfaces;
  };
  egress = c.networking.nftables.tables.factory-egress.content;
  slices = mapAttrs (_: s: s.sliceConfig) c.systemd.slices;
  nixDaemonMemory = sub [
    "MemoryHigh"
    "MemoryMax"
    "Slice"
  ] c.systemd.services.nix-daemon.serviceConfig;
  oomd = { inherit (c.systemd.oomd) enable enableUserSlices; };
  factoryUnits = builtins.filter (n: builtins.match "(factory|claude).*" n != null) (
    attrNames c.systemd.services
  );
  factoryTimers = mapAttrs (_: t: t.timerConfig) (
    keep (n: builtins.match "factory.*" n != null) c.systemd.timers
  );
  tmpfiles = c.systemd.tmpfiles.rules;
  etc = attrNames c.environment.etc;
  managedPolicy = builtins.fromJSON c.environment.etc."claude-code/managed-settings.json".source.text;
  approver =
    if c.environment.etc ? "kategory/approver" then
      c.environment.etc."kategory/approver".text
    else
      null;
  stateVersion = c.system.stateVersion;
  home =
    let
      h = c.home-manager.users.${c.myConfig.user.name};
    in
    {
      files = attrNames h.home.file;
      # What chief and the admin agent are told and allowed, and the account's
      # own nix.conf.
      texts = mapAttrs (_: textOf) (
        keep (
          n: builtins.match "(chief|admin)/(CLAUDE.md|.claude/settings.json)|.*nix/nix.conf" n != null
        ) h.home.file
      );
      git = { inherit (h.programs.git.settings.user) name email; };
      services = mapAttrs (
        _: s:
        removeAttrs (s.Service or { }) [
          "ExecStart"
          "Environment"
        ]
      ) h.systemd.user.services;
      slices = mapAttrs (_: s: s.Slice or { }) h.systemd.user.slices;
      timers = attrNames h.systemd.user.timers;
      sessionVariables = attrNames h.home.sessionVariables;
    };
}
