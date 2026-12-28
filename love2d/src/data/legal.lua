-- FateForce LÖVE2D — Info, Privacy Policy, Terms & Conditions, Contact & Bug Reports
local M = {}

M.TABS = {
  { id = "about",   label = "About" },
  { id = "privacy", label = "Privacy" },
  { id = "terms",   label = "Terms" },
  { id = "contact", label = "Contact" },
  { id = "report",  label = "Report" },
}

M.TEXT = {
  about = {
    "FateForce — Original Slot-Based Tactical Auto-Battler",
    "Modes: Solo Campaign, Infinite Mode, 2P Duel, Boss Rush, Daily & Lab.",
    "Features: 3x3 Slot Draft, 10 Animated Emotes, 4 Painted Biomes,",
    "4x10 Branching World Maps, Hero Forge, 12-Node Skill Tree & Store.",
    "100% Free-to-Play offline. Zero ads, zero real-money gambling.",
  },
  privacy = {
    "Privacy Policy (Effective Dec 28, 2026)",
    "All saves, accounts, custom heroes & battle reports live strictly",
    "on your device (love.filesystem). Nothing leaves your phone.",
    "No ad SDKs, no analytics, no camera/microphone permissions.",
    "Erase data anytime from Settings or Android App Storage.",
  },
  terms = {
    "Terms & Conditions (Updated Dec 28, 2026)",
    "Gold, Essence, Shards & Embers are fictional in-game items with",
    "zero real-world monetary value. Not real-money gambling.",
    "Local saves may be lost if app storage is cleared or uninstalled.",
    "Game is under active development; balance & visuals may change.",
  },
  contact = {
    "Contact Us",
    "Support Email: support@fateforce-game.example",
    "(Replace placeholder email before Play Store / App Store release.)",
    "Include: Device/OS, Mode, Wave & description of the issue.",
  },
}

return M
