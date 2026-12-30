import { render } from "preact";
import "./styles.css";
import { App } from "./ui/App";

const root = document.getElementById("root");
if (root) {
  render(<App />, root);
}

if ("serviceWorker" in navigator && import.meta.env.PROD) {
  window.addEventListener("load", () => {
    navigator.serviceWorker.register(`${import.meta.env.BASE_URL}sw.js`).catch(() => {});
  });
}
