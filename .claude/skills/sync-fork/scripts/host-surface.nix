# What a sync must not change unseen on the evaluated host: how it boots and is
# reached, who may log in, whose identity and approval it uses, what it trusts.
# Secrets appear as declarations, never values: evaluating decrypts nothing.
# An option upstream renames breaks this file: point it at the new name.
c:
let
  inherit (builtins) mapAttrs attrNames removeAttrs;
  sub =
    names:
    builtins.intersectAttrs (
      builtins.listToAttrs (
        map (n: {
          name = n;
          value = null;
        }) names
      )
    );
  # The name of a file in the store, without the hash each commit changes.
  fileName =
    path: builtins.elemAt (builtins.match "([a-z0-9]{32}-)?(.*)" (baseNameOf (toString path))) 1;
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
  users =
    mapAttrs
      (_: u: {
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
      })
      (
        builtins.listToAttrs (
          map (n: {
            name = n;
            value = c.users.users.${n};
          }) (builtins.filter (n: c.users.users.${n}.isNormalUser || n == "root") (attrNames c.users.users))
        )
      );
  allKeys = builtins.concatMap (n: c.users.users.${n}.openssh.authorizedKeys.keys) (
    attrNames c.users.users
  );
  sshd = {
    inherit (c.services.openssh) enable openFirewall ports;
    inherit (c.services.openssh.settings)
      AllowUsers
      PermitRootLogin
      PasswordAuthentication
      KbdInteractiveAuthentication
      AllowTcpForwarding
      ;
  };
  sudo = { inherit (c.security.sudo) wheelNeedsPassword execWheelOnly extraRules; };
  polkit = c.security.polkit.extraConfig;
  tailscale = {
    inherit (c.services.tailscale)
      enable
      openFirewall
      extraUpFlags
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
  nixSettings = sub [
    "substituters"
    "extra-substituters"
    "trusted-substituters"
    "trusted-public-keys"
    "extra-trusted-public-keys"
    "trusted-users"
    "allowed-users"
    "sandbox"
    "accept-flake-config"
    "max-jobs"
    "cores"
    "min-free"
    "max-free"
    "allow-import-from-derivation"
  ] c.nix.settings;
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
    removeAttrs c.systemd.timers (
      builtins.filter (n: builtins.match "factory.*" n == null) (attrNames c.systemd.timers)
    )
  );
  tmpfiles = c.systemd.tmpfiles.rules;
  etc = builtins.filter (n: builtins.match "(claude|kategory).*" n != null) (
    attrNames c.environment.etc
  );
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
      git = { inherit (h.programs.git.settings.user) name email; };
      services = mapAttrs (
        _: s:
        builtins.removeAttrs (s.Service or { }) [
          "ExecStart"
          "Environment"
        ]
      ) h.systemd.user.services;
      slices = mapAttrs (_: s: s.Slice or { }) h.systemd.user.slices;
      timers = attrNames h.systemd.user.timers;
      sessionVariables = attrNames h.home.sessionVariables;
    };
}
