// 【指のガイド】キーを押したときに、そのキーを押す指を手の絵で光らせる（#66）
// どの指で押すかは、画面のキーボードの各キーの data-finger に書いてある
const FINGER_NAMES = {
  "left-pinky": "左手の小指",
  "left-ring": "左手の薬指",
  "left-middle": "左手の中指",
  "left-index": "左手の人差し指",
  "right-index": "右手の人差し指",
  "right-middle": "右手の中指",
  "right-ring": "右手の薬指",
  "right-pinky": "右手の小指",
  thumb: "親指",
};
const PRESSED_DURATION = 600; // 指を光らせておく時間（ミリ秒）
let clearTimer = null;

// 手元のキーボードで押したキーに当たる、画面のキーボードのキーを返す
export function findGuideKey(event) {
  const keys = { " ": "space", Backspace: "backspace", Enter: "enter" };
  const dataKey = keys[event.key] || event.key.toLowerCase();
  const elements = document.querySelectorAll(
    `#keyboard-layout .key[data-key="${CSS.escape(dataKey)}"]`
  );
  // shift は左右に 1 つずつある。右の shift は event.location が 2
  return dataKey === "shift" && event.location === 2
    ? elements[elements.length - 1]
    : elements[0];
}

export function showFingerGuide(keyElement) {
  const guide = document.getElementById("finger-guide");
  const finger = keyElement?.dataset.finger;
  if (!guide || !finger) {
    return;
  }

  clearFingerGuide();
  guide
    .querySelectorAll(`[data-finger="${finger}"]`)
    .forEach((element) => element.classList.add("is-pressed"));
  keyElement.classList.add("is-guided");
  const label =
    keyElement.dataset.key.length === 1
      ? keyElement.textContent.toUpperCase()
      : keyElement.textContent;
  document.getElementById(
    "finger-guide-caption"
  ).textContent = `${label} は${FINGER_NAMES[finger]}で押す`;

  clearTimeout(clearTimer);
  clearTimer = setTimeout(clearFingerGuide, PRESSED_DURATION);
}

function clearFingerGuide() {
  document
    .querySelectorAll("#finger-guide .is-pressed, #keyboard-layout .is-guided")
    .forEach((element) =>
      element.classList.remove("is-pressed", "is-guided")
    );
}
