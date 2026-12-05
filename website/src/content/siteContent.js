import {
  Code,
  DeviceMobile,
  Lightning,
  LockSimple,
} from "@phosphor-icons/react";

export const links = {
  download:
    "https://github.com/clayisthegoat/PinpointApp/releases/latest/download/Pinpoint-unsigned.ipa",
  release: "https://github.com/clayisthegoat/PinpointApp/releases/tag/v2.0.0",
  widget: "https://github.com/clayisthegoat/PinpointApp/releases/download/v2.0.0/Pinpoint-widget-resign.ipa",
  github: "https://github.com/clayisthegoat/PinpointApp",
  setup: "#setup",
  fullSetup: "https://github.com/clayisthegoat/PinpointApp#installation",
  sideStore: "https://docs.sidestore.io/docs/installation/install",
  altStore: "https://faq.altstore.io/altstore-classic/altserver",
  localDevVPN: "https://apps.apple.com/app/id6755608044",
  developerMode:
    "https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device",
  pairingTool: "https://github.com/jkcoxson/idevice_pair",
  contributing:
    "https://github.com/clayisthegoat/PinpointApp/blob/main/CONTRIBUTING.md",
  security: "https://github.com/clayisthegoat/PinpointApp/blob/main/SECURITY.md",
  license: "https://github.com/clayisthegoat/PinpointApp/blob/main/LICENSE",
};

const assetUrl = (filename) => `${import.meta.env.BASE_URL}${filename}`;

export const assets = {
  icon: assetUrl("waypoint-icon.png"),
  heroPhone: assetUrl("waypoint-hero-phone-v3.png"),
  setupIllustration: assetUrl("waypoint-setup-illustration-v2.png"),
  journeySurface: assetUrl("waypoint-journey-surface-v2.png"),
};

export const proofPoints = [
  { label: "Open source", icon: Code },
  { label: "No jailbreak", icon: LockSimple },
  { label: "No JIT", icon: Lightning },
  { label: "iOS 17.4+", icon: DeviceMobile },
];

export const capabilities = [
  {
    title: "Plan a route",
    body: "Add and reorder stops, preview the route, and save it for your next walk or drive.",
    tone: "mint",
  },
  {
    title: "Make the map yours",
    body: "Switch map layers, customize favorite pins, and choose a control panel layout.",
    tone: "coral",
  },
  {
    title: "Check your session",
    body: "See when a location update last succeeded and reconnect at the last location if the session drops.",
    tone: "blue",
  },
];

export const setupSteps = [
  {
    title: "Choose an installer.",
    body:
      "Pinpoint is distributed as an unsigned IPA. Use SideStore or AltStore Classic to sign and install it.",
    tone: "mint",
    actions: [
      { label: "Install SideStore", href: links.sideStore },
      { label: "Use AltStore", href: links.altStore },
    ],
  },
  {
    title: "Prepare your iPhone.",
    body:
      "When your installer prompts you, enable Developer Mode and restart. Install LocalDevVPN and accept its VPN permission once.",
    tone: "coral",
    actions: [
      { label: "Developer Mode help", href: links.developerMode },
      { label: "Get LocalDevVPN", href: links.localDevVPN },
    ],
  },
  {
    title: "Download Pinpoint.",
    body: "Get the latest IPA, then open it in SideStore or AltStore to install it.",
    tone: "blue",
    actions: [{ label: "Download IPA", href: links.download }],
  },
  {
    title: "Start and pair.",
    body:
      "Choose a location and tap Set location or Start on mobile data. Pinpoint follows the active connection. If asked, import directly from SideStore or select this iPhone's pairing file from Files.",
    tone: "mint",
  },
  {
    title: "Let setup finish.",
    body:
      "Keep Pinpoint open while it downloads about 17 MB of support files. On Wi-Fi, wait for Pinpoint to confirm the session. On mobile data, follow the two guided Airplane Mode prompts.",
    tone: "coral",
  },
];
