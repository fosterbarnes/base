import { getVersion } from "@tauri-apps/api/app";

document.querySelector("main")!.textContent = `starter v${await getVersion()}`;
