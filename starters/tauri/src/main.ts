import { invoke } from "@tauri-apps/api/core";
import { getCurrentWindow } from "@tauri-apps/api/window";

interface Settings {
  checkForUpdates: boolean;
  rememberWindow: boolean;
  page: string | null;
}

interface About {
  version: string;
  platform: string;
  install: string;
  settings: string;
}

const byId = <T extends HTMLElement = HTMLElement>(id: string) => document.getElementById(id) as T;
const tabs = [...document.querySelectorAll<HTMLButtonElement>('[role="tab"]')];
const rememberWindow = byId<HTMLInputElement>("remember-window");
const checkForUpdates = byId<HTMLInputElement>("check-for-updates");
const checkNow = byId<HTMLButtonElement>("check-now");
const openRelease = byId("open-release");
const updateStatus = byId("update-status");
const settingsStatus = byId("settings-status");
let page = "Home";

function showPage(name: string) {
  page = name;
  for (const tab of tabs) {
    const selected = tab.textContent === name;
    tab.ariaSelected = String(selected);
    tab.tabIndex = selected ? 0 : -1;
    byId(tab.textContent!).hidden = !selected;
  }
}

function showSettings(settings: Settings) {
  rememberWindow.checked = settings.rememberWindow;
  checkForUpdates.checked = settings.checkForUpdates;
}

async function save() {
  try {
    await invoke("save_settings", {
      checkForUpdates: checkForUpdates.checked,
      rememberWindow: rememberWindow.checked,
      page,
    });
  } catch (error) {
    settingsStatus.textContent = String(error);
  }
}

// At startup only a new version is worth a message.
async function findUpdate(asked: boolean) {
  checkNow.disabled = true;
  openRelease.hidden = true;
  updateStatus.textContent = asked ? "Checking..." : "";
  try {
    const newer = await invoke<string | null>("find_update");
    if (newer) {
      updateStatus.textContent = `Version ${newer} is available.`;
      openRelease.hidden = false;
      await getCurrentWindow().setTitle("starter (update available)");
    } else if (asked) {
      updateStatus.textContent = "This is the latest version.";
    }
  } catch (error) {
    updateStatus.textContent = asked ? String(error) : "";
  } finally {
    checkNow.disabled = false;
  }
}

async function changeFile(command: string) {
  try {
    const message = await invoke<string | null>(command);
    if (!message) return;
    showSettings(await invoke<Settings>("load_settings"));
    settingsStatus.textContent = message;
  } catch (error) {
    settingsStatus.textContent = String(error);
  }
}

for (const [index, tab] of tabs.entries()) {
  tab.addEventListener("click", () => {
    showPage(tab.textContent!);
    void save();
  });
  tab.addEventListener("keydown", (event) => {
    const step = event.key === "ArrowRight" ? 1 : event.key === "ArrowLeft" ? -1 : 0;
    if (!step) return;
    const next = tabs[(index + step + tabs.length) % tabs.length]!;
    next.click();
    next.focus();
  });
}
for (const box of [rememberWindow, checkForUpdates]) {
  box.addEventListener("change", () => {
    settingsStatus.textContent = "";
    void save();
  });
}
for (const button of document.querySelectorAll<HTMLElement>("[data-open]")) {
  button.addEventListener("click", () => void invoke("open_place", { place: button.dataset.open }));
}
checkNow.addEventListener("click", () => void findUpdate(true));
openRelease.addEventListener("click", () => void invoke("open_place", { place: "release" }));
byId("import").addEventListener("click", () => void changeFile("import_settings"));
byId("export").addEventListener("click", () => void changeFile("export_settings"));
byId("reset").addEventListener("click", () => void changeFile("reset_settings"));

const [settings, about] = await Promise.all([invoke<Settings>("load_settings"), invoke<About>("about")]);
showSettings(settings);
showPage(tabs.some((tab) => tab.textContent === settings.page) ? settings.page! : "Home");
byId("about-title").textContent = `starter (${about.platform})`;
byId("about-version").textContent = `v${about.version}`;
byId("about-install").textContent = about.install;
byId("about-settings").textContent = about.settings;
if (settings.checkForUpdates) void findUpdate(false);
